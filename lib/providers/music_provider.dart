import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:audioplayers/audioplayers.dart';
import '../models/song.dart';
import '../models/playlist.dart';
import '../models/lyric_line.dart';
import '../services/saavn_service.dart';
import '../services/spotify_service.dart';
import '../services/lyrics_service.dart';
import '../services/storage_service.dart';
import '../services/aura_audio_handler.dart';

class MusicProvider with ChangeNotifier {
  final AudioPlayer _player = AudioPlayer();
  final AuraAudioHandler? _audioHandler;

  // Playback state
  Song? _currentSong;
  bool _isPlaying = false;
  bool _isLoading = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _isShuffle = false;
  bool _isRepeat = false;

  // Queue & Collections
  List<Song> _queue = [];
  int _currentIndex = -1;
  List<Playlist> _playlists = [];
  List<Song> _likedSongs = [];
  List<Song> _recentSongs = [];

  // Lyrics
  SongLyrics? _currentLyrics;
  bool _isLoadingLyrics = false;

  // Quality preference ('320', '160', '96')
  String _audioQuality = '320';

  // Subscriptions
  StreamSubscription? _posSub;
  StreamSubscription? _durSub;
  StreamSubscription? _stateSub;
  StreamSubscription? _completeSub;

  MusicProvider({AuraAudioHandler? audioHandler}) : _audioHandler = audioHandler {
    _initAudioHandler();
    _init();
  }

  void _initAudioHandler() {
    if (_audioHandler == null) return;
    _audioHandler.onPlay = () async => await togglePlayPause();
    _audioHandler.onPause = () async => await togglePlayPause();
    _audioHandler.onNext = () => next();
    _audioHandler.onPrevious = () => previous();
    _audioHandler.onSeek = (pos) async => await seek(pos);
    _audioHandler.getPlaylists = () => _playlists;
    _audioHandler.onPlayMediaId = (id) async {
      for (final pl in _playlists) {
        final match = pl.tracks.where((t) => t.id == id);
        if (match.isNotEmpty) {
          playSong(match.first, queue: pl.tracks);
          break;
        }
      }
    };
  }

  void _syncNotification() {
    if (_currentSong != null && _audioHandler != null) {
      _audioHandler.updateMediaNotification(
        song: _currentSong!,
        isPlaying: _isPlaying,
        position: _position,
        duration: _duration,
      );
    }
  }

  // Getters
  Song? get currentSong => _currentSong;
  bool get isPlaying => _isPlaying;
  bool get isLoading => _isLoading;
  Duration get position => _position;
  Duration get duration => _duration;
  bool get isShuffle => _isShuffle;
  bool get isRepeat => _isRepeat;
  List<Song> get queue => _queue;
  int get currentIndex => _currentIndex;
  List<Playlist> get playlists => _playlists;
  List<Song> get likedSongs => _likedSongs;
  List<Song> get recentSongs => _recentSongs;
  SongLyrics? get currentLyrics => _currentLyrics;
  bool get isLoadingLyrics => _isLoadingLyrics;
  String get audioQuality => _audioQuality;

  bool isLiked(String songId) => _likedSongs.any((s) => s.id == songId);

  Future<void> refreshPlaylists() async {
    _playlists = await StorageService.loadPlaylists();
    notifyListeners();
  }

  Future<void> _init() async {
    _playlists = await StorageService.loadPlaylists();
    _likedSongs = await StorageService.loadLikedSongs();
    _recentSongs = await StorageService.loadRecentSongs();
    _audioQuality = await StorageService.loadAudioQuality();
    notifyListeners();

    _posSub = _player.onPositionChanged.listen((p) {
      _position = p;
      notifyListeners();
    });

    _durSub = _player.onDurationChanged.listen((d) {
      _duration = d;
      _syncNotification();
      notifyListeners();
    });

    _stateSub = _player.onPlayerStateChanged.listen((state) {
      _isPlaying = state == PlayerState.playing;
      _syncNotification();
      notifyListeners();
    });

    _completeSub = _player.onPlayerComplete.listen((_) {
      if (_isRepeat) {
        _player.seek(Duration.zero);
        _player.resume();
      } else {
        next();
      }
    });
  }

  bool _isFetchingAutoplay = false;

  /// Plays a given song with automatic multi-tier stream resolution
  Future<void> playSong(
    Song song, {
    List<Song>? queue,
    int? index,
    bool autoRecommend = true,
  }) async {
    if (queue != null) {
      _queue = List.from(queue);
      _currentIndex = index ?? _queue.indexOf(song);
    } else if (!_queue.contains(song)) {
      _queue = [song];
      _currentIndex = 0;
    }

    _isLoading = true;
    _currentSong = song;
    _position = Duration.zero;
    _duration = Duration(seconds: song.duration);
    _currentLyrics = null;
    notifyListeners();

    // 1. Fetch Lyrics in parallel
    _loadLyrics(song.title, song.artist);

    // 2. Resolve stream URL if not present or expired
    String? streamUrl = song.streamUrl;
    Song resolved = song;

    if (streamUrl == null || streamUrl.isEmpty) {
      final query = '${song.title} ${song.artist}';
      final res = await SaavnService.resolveTrack(query, quality: _audioQuality);
      if (res != null && res.streamUrl != null && res.streamUrl!.isNotEmpty) {
        streamUrl = res.streamUrl;
        resolved = song.copyWith(
          streamUrl: streamUrl,
          image: res.image.isNotEmpty ? res.image : song.image,
          duration: res.duration > 0 ? res.duration : song.duration,
          artist: song.artist.contains('Various') ? res.artist : song.artist,
        );
      }
    }

    if (streamUrl != null && streamUrl.isNotEmpty) {
      _currentSong = resolved;
      if (_currentIndex >= 0 && _currentIndex < _queue.length) {
        _queue[_currentIndex] = resolved;
      }
      try {
        await _player.stop();
        await _player.play(UrlSource(streamUrl));
        _addToRecent(resolved);
        _syncNotification();
      } catch (e) {
        debugPrint('Playback error: $e');
      }
    }

    _isLoading = false;
    _syncNotification();
    notifyListeners();

    // 3. Spotify / YouTube Music Autoplay: automatically queue up similar songs!
    if (autoRecommend && _queue.length <= 1) {
      _populateAutoplayQueue(resolved);
    }
  }

  /// Automatically fetches similar songs by artist/genre and appends to the queue
  Future<void> _populateAutoplayQueue(Song seedSong) async {
    if (_isFetchingAutoplay) return;
    _isFetchingAutoplay = true;

    try {
      final cleanArtist = seedSong.artist.split(RegExp(r'[,&-]|ft\.|feat\.'))[0].trim();
      final query = cleanArtist.isNotEmpty ? '$cleanArtist songs' : seedSong.title;
      final results = await SaavnService.search(query, quality: _audioQuality);

      final newTracks = results.where((item) {
        final sameTitle = item.title.toLowerCase().trim() == seedSong.title.toLowerCase().trim();
        final alreadyInQueue = _queue.any((q) => q.title.toLowerCase().trim() == item.title.toLowerCase().trim());
        return !sameTitle && !alreadyInQueue;
      }).toList();

      if (newTracks.isNotEmpty) {
        _queue.addAll(newTracks.take(15));
        notifyListeners();
      }
    } catch (_) {}

    _isFetchingAutoplay = false;
  }

  Future<void> _loadLyrics(String title, String artist) async {
    _isLoadingLyrics = true;
    notifyListeners();

    final lyrics = await LyricsService.getLyrics(title, artist);
    _currentLyrics = lyrics;
    _isLoadingLyrics = false;
    notifyListeners();
  }

  Future<void> togglePlayPause() async {
    if (_isPlaying) {
      await _player.pause();
    } else {
      if (_currentSong != null) {
        await _player.resume();
      }
    }
    _syncNotification();
  }

  Future<void> seek(Duration position) async {
    await _player.seek(position);
    _position = position;
    _syncNotification();
  }

  Future<void> next() async {
    if (_queue.isEmpty) return;

    if (_isShuffle && _queue.length > 1) {
      final nextIdx = (DateTime.now().millisecondsSinceEpoch) % _queue.length;
      playSong(_queue[nextIdx], queue: _queue, index: nextIdx, autoRecommend: false);
      return;
    }

    if (_currentIndex + 1 < _queue.length) {
      _currentIndex++;
      playSong(_queue[_currentIndex], queue: _queue, index: _currentIndex, autoRecommend: false);

      // Approaching end of queue: fetch more recommended tracks proactively
      if (_queue.length - _currentIndex <= 3 && _currentSong != null) {
        _populateAutoplayQueue(_currentSong!);
      }
    } else {
      // End of queue reached: fetch more autoplay tracks dynamically!
      if (_currentSong != null) {
        await _populateAutoplayQueue(_currentSong!);
        if (_currentIndex + 1 < _queue.length) {
          _currentIndex++;
          playSong(_queue[_currentIndex], queue: _queue, index: _currentIndex, autoRecommend: false);
          return;
        }
      }
      // Loop back if nothing found
      _currentIndex = 0;
      playSong(_queue[0], queue: _queue, index: 0, autoRecommend: false);
    }
  }

  void previous() {
    if (_queue.isEmpty) return;
    if (_position.inSeconds > 3) {
      seek(Duration.zero);
      return;
    }
    if (_currentIndex - 1 >= 0) {
      _currentIndex--;
      playSong(_queue[_currentIndex], queue: _queue, index: _currentIndex);
    } else {
      seek(Duration.zero);
    }
  }

  void toggleShuffle() {
    _isShuffle = !_isShuffle;
    notifyListeners();
  }

  void toggleRepeat() {
    _isRepeat = !_isRepeat;
    notifyListeners();
  }

  void toggleLike(Song song) {
    final idx = _likedSongs.indexWhere((s) => s.title == song.title && s.artist == song.artist);
    if (idx >= 0) {
      _likedSongs.removeAt(idx);
    } else {
      _likedSongs.insert(0, song);
    }
    StorageService.saveLikedSongs(_likedSongs);
    notifyListeners();
  }

  void _addToRecent(Song song) {
    _recentSongs.removeWhere((s) => s.title == song.title && s.artist == song.artist);
    _recentSongs.insert(0, song);
    if (_recentSongs.length > 30) {
      _recentSongs = _recentSongs.sublist(0, 30);
    }
    StorageService.saveRecentSongs(_recentSongs);
    notifyListeners();
  }

  Future<bool> importSpotifyPlaylist(String url) async {
    final playlist = await SpotifyService.parsePlaylist(url);
    if (playlist != null && playlist.tracks.isNotEmpty) {
      _playlists.insert(0, playlist);
      await StorageService.savePlaylists(_playlists);
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<void> importTextPlaylist(String name, String text) async {
    final playlist = SpotifyService.parseTextList(text, name: name);
    if (playlist.tracks.isNotEmpty) {
      _playlists.insert(0, playlist);
      await StorageService.savePlaylists(_playlists);
      notifyListeners();
    }
  }

  Future<void> deletePlaylist(String playlistId) async {
    _playlists.removeWhere((p) => p.id == playlistId);
    await StorageService.savePlaylists(_playlists);
    notifyListeners();
  }

  Future<void> setAudioQuality(String quality) async {
    _audioQuality = quality;
    await StorageService.saveAudioQuality(quality);
    notifyListeners();
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _durSub?.cancel();
    _stateSub?.cancel();
    _completeSub?.cancel();
    _player.dispose();
    super.dispose();
  }
}
