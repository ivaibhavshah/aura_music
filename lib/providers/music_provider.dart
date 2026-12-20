import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart' hide AndroidAudioFocus;
import '../models/song.dart';
import '../models/playlist.dart';
import '../models/lyric_line.dart';
import '../models/dial_item.dart';
import '../services/saavn_service.dart';
import '../services/spotify_service.dart';
import '../services/youtube_service.dart';
import '../services/download_service.dart';
import '../services/lyrics_service.dart';
import '../services/storage_service.dart';
import '../services/aura_audio_handler.dart';
import '../services/lyrics_translation_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MusicProvider with ChangeNotifier {
  final AudioPlayer _player = AudioPlayer();
  final AuraAudioHandler? _audioHandler;

  // Playback state
  Song? _currentSong;
  bool _isPlaying = false;
  bool _isLoading = false;
  bool _isOffline = false;
  String? _playbackError;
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
  List<Song> _mostPlayedSongs = [];
  List<Song> _downloadedSongs = [];

  // Lyrics
  SongLyrics? _currentLyrics;
  bool _isLoadingLyrics = false;
  String _lyricsLanguage = 'original';
  bool _isTranslatingLyrics = false;
  List<LyricLine> _displayLyricLines = [];

  // Quality preference ('320', '160', '96')
  String _audioQuality = '320';

  // Speed Dial pins
  List<DialItem> _pinnedDials = [];

  // Real-time audio effects
  double _playbackSpeed = 1.0;
  double _spatialBalance = 0.0;
  bool _is8DEnabled = false;
  bool _effectsLocked = true;
  Timer? _spatialTimer;
  double _spatialPhase = 0.0;

  // Subscriptions
  StreamSubscription? _posSub;
  StreamSubscription? _durSub;
  StreamSubscription? _stateSub;
  StreamSubscription? _completeSub;
  StreamSubscription? _noisySub;
  StreamSubscription? _interruptionSub;
  AudioSession? _audioSession;
  Future<void>? _audioSessionInit;
  bool _resumeAfterInterruption = false;

  MusicProvider({AuraAudioHandler? audioHandler}) : _audioHandler = audioHandler {
    _initAudioHandler();
    _init();
  }

  void _initAudioHandler() {
    if (_audioHandler == null) return;
    _audioHandler.onPlay = () => play();
    _audioHandler.onPause = () => pause();
    _audioHandler.onPlayPause = () => togglePlayPause();
    _audioHandler.onStop = () => stop();
    _audioHandler.onNext = () => next();
    _audioHandler.onPrevious = () => previous();
    _audioHandler.onSeek = (pos) => seek(pos);
    _audioHandler.getPlaylists = () => _playlists;
    _audioHandler.getLikedSongs = () => _likedSongs;
    _audioHandler.getRecentSongs = () => _recentSongs;
    _audioHandler.getMostPlayedSongs = () => _mostPlayedSongs;
    _audioHandler.getDownloadedSongs = () => _downloadedSongs;
    _audioHandler.getQueueSongs = () => _queue;
    _audioHandler.getCurrentSong = () => _currentSong;
    _audioHandler.getLyricsLines = () => _displayLyricLines;
    _audioHandler.getPlainLyrics = () => _currentLyrics?.plainLyrics;
    _audioHandler.onPlaySong = (song) => playSong(song);
    _audioHandler.onSearchSongs = (query) => SaavnService.search(query, quality: _audioQuality);
    _audioHandler.onSkipToQueueItem = (index) async {
      if (index >= 0 && index < _queue.length) {
        _currentIndex = index;
        await playSong(_queue[index], queue: _queue, index: index, autoRecommend: false);
      }
    };
    _audioHandler.onPlayMediaId = (id) async {
      if (id.startsWith('queue:')) {
        final parts = id.split(':');
        final idx = parts.length > 1 ? int.tryParse(parts[1]) : null;
        if (idx != null && idx >= 0 && idx < _queue.length) {
          _currentIndex = idx;
          await playSong(_queue[idx], queue: _queue, index: idx, autoRecommend: false);
          return;
        }
      }
      if (id.startsWith('liked:')) {
        final songId = id.substring('liked:'.length);
        final match = _likedSongs.where((t) => t.id == songId);
        if (match.isNotEmpty) {
          await playSong(match.first, queue: _likedSongs);
          return;
        }
      }
      if (id.startsWith('recent:')) {
        final songId = id.substring('recent:'.length);
        final match = _recentSongs.where((t) => t.id == songId);
        if (match.isNotEmpty) {
          await playSong(match.first, queue: _recentSongs);
          return;
        }
      }
      if (id.startsWith('most_played:')) {
        final songId = id.substring('most_played:'.length);
        final match = _mostPlayedSongs.where((t) => t.id == songId);
        if (match.isNotEmpty) {
          await playSong(match.first, queue: _mostPlayedSongs);
          return;
        }
      }
      if (id.startsWith('downloads:')) {
        final songId = id.substring('downloads:'.length);
        final match = _downloadedSongs.where((t) => t.id == songId);
        if (match.isNotEmpty) {
          await playSong(match.first, queue: _downloadedSongs);
          return;
        }
      }
      if (id.startsWith('pl:')) {
        final rest = id.substring('pl:'.length);
        final sep = rest.indexOf(':');
        if (sep > 0) {
          final plId = rest.substring(0, sep);
          final songId = rest.substring(sep + 1);
          final pls = _playlists.where((p) => p.id == plId);
          if (pls.isNotEmpty) {
            final match = pls.first.tracks.where((t) => t.id == songId);
            if (match.isNotEmpty) {
              await playSong(match.first, queue: pls.first.tracks);
              return;
            }
          }
        }
      }
      for (final pl in _playlists) {
        final match = pl.tracks.where((t) => t.id == id);
        if (match.isNotEmpty) {
          await playSong(match.first, queue: pl.tracks);
          return;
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
  bool get isOffline => _isOffline;
  String? get playbackError => _playbackError;
  Duration get position => _position;
  Duration get duration => _duration;
  bool get isShuffle => _isShuffle;
  bool get isRepeat => _isRepeat;
  List<Song> get queue => _queue;
  int get currentIndex => _currentIndex;
  List<Playlist> get playlists => _playlists;
  List<Song> get likedSongs => _likedSongs;
  List<Song> get recentSongs => _recentSongs;
  List<Song> get mostPlayedSongs => _mostPlayedSongs;
  List<Song> get downloadedSongs => _downloadedSongs;
  SongLyrics? get currentLyrics => _currentLyrics;
  bool get isLoadingLyrics => _isLoadingLyrics;
  String get lyricsLanguage => _lyricsLanguage;
  bool get isTranslatingLyrics => _isTranslatingLyrics;
  List<LyricLine> get displayLyricLines => _displayLyricLines;
  String get audioQuality => _audioQuality;
  List<DialItem> get pinnedDials => List.unmodifiable(_pinnedDials);
  double get playbackSpeed => _playbackSpeed;
  double get spatialBalance => _spatialBalance;
  bool get is8DEnabled => _is8DEnabled;
  bool get effectsLocked => _effectsLocked;
  bool get hasActiveEffects =>
      (_playbackSpeed - 1.0).abs() > 0.01 ||
      _is8DEnabled ||
      _spatialBalance.abs() > 0.01;

  bool isPinned(String key) => _pinnedDials.any((d) => d.key == key);

  bool isLiked(String songId) => _likedSongs.any((s) => s.id == songId);
  bool isDownloaded(String songId) => _downloadedSongs.any((s) => s.id == songId);

  Future<void> refreshPlaylists() async {
    _playlists = await StorageService.loadPlaylists();
    notifyListeners();
  }

  Future<void> _init() async {
    try {
      final audioContext = AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: false,
          stayAwake: true,
          audioFocus: AndroidAudioFocus.none,
          usageType: AndroidUsageType.media,
          contentType: AndroidContentType.music,
        ),
      );
      await AudioPlayer.global.setAudioContext(audioContext);
      await _player.setAudioContext(audioContext);
    } catch (_) {}

    _audioSessionInit = _initAudioSession();
    _playlists = await StorageService.loadPlaylists();
    _likedSongs = Song.deduplicate(await StorageService.loadLikedSongs());
    _recentSongs = Song.deduplicate(await StorageService.loadRecentSongs());
    _mostPlayedSongs = Song.deduplicate(await StorageService.loadMostPlayed());
    _downloadedSongs = Song.deduplicate(await StorageService.loadDownloadedSongs());
    _audioQuality = await StorageService.loadAudioQuality();
    _pinnedDials = await StorageService.loadPinnedDials();
    final prefs = await SharedPreferences.getInstance();
    _lyricsLanguage = prefs.getString('aura_lyrics_lang') ?? 'original';
    notifyListeners();
    checkConnectivity();

    _posSub = _player.onPositionChanged.listen((p) {
      _position = p;
      _audioHandler?.onPlaybackPositionChanged(p);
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

  Future<bool> checkConnectivity() async {
    try {
      final result = await InternetAddress.lookup('jiosaavn.com').timeout(const Duration(seconds: 2));
      final online = result.isNotEmpty && result.first.rawAddress.isNotEmpty;
      if (_isOffline == online) {
        _isOffline = !online;
        notifyListeners();
      }
      return online;
    } catch (_) {
      if (!_isOffline) {
        _isOffline = true;
        notifyListeners();
      }
      return false;
    }
  }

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
    _audioHandler?.syncQueue(_queue);

    _isLoading = true;
    _playbackError = null;
    _currentSong = song;
    _position = Duration.zero;
    _duration = Duration(seconds: song.duration);
    _currentLyrics = null;
    notifyListeners();

    // Stop any currently playing track immediately so old audio never lingers
    try {
      await _player.stop();
      _isPlaying = false;
    } catch (_) {}

    // 1. Check if local offline file exists first
    Song? downloadedMatch;
    for (final s in _downloadedSongs) {
      if (s.id == song.id) {
        downloadedMatch = s;
        break;
      }
    }
    final localPath = downloadedMatch?.localFilePath ?? song.localFilePath;
    if (localPath != null && File(localPath).existsSync()) {
      final offlineSong = (downloadedMatch ?? song).copyWith(localFilePath: localPath);
      _currentSong = offlineSong;
      if (_currentIndex >= 0 && _currentIndex < _queue.length) {
        _queue[_currentIndex] = offlineSong;
      }
      try {
        await _setAudioSessionActive(true);
        await _player.play(DeviceFileSource(localPath));
        if (!kIsWeb && Platform.isAndroid && _audioHandler != null) {
          unawaited(AudioService.androidForceEnableMediaButtons());
        }
        _addToRecent(offlineSong);
        _syncNotification();
      } catch (e) {
        debugPrint('Local playback error: $e');
        _playbackError = 'Could not play offline file for "${song.title}"';
      }
      _isLoading = false;
      _syncNotification();
      notifyListeners();
      if (!_isOffline) {
        _loadLyrics(song.title, song.artist);
      }
      return;
    }

    // 2. Fetch Lyrics in parallel (online)
    _loadLyrics(song.title, song.artist);

    // 3. Resolve stream URL if not present or expired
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
        await _setAudioSessionActive(true);
        await _player.play(UrlSource(streamUrl));
        if (!kIsWeb && Platform.isAndroid && _audioHandler != null) {
          unawaited(AudioService.androidForceEnableMediaButtons());
        }
        _isOffline = false;
        _addToRecent(resolved);
        _syncNotification();
      } catch (e) {
        debugPrint('Playback error: $e');
        await checkConnectivity();
        _isPlaying = false;
        _playbackError = _isOffline
            ? 'Offline: "${song.title}" is not downloaded'
            : 'Playback failed for "${song.title}"';
      }
    } else {
      await checkConnectivity();
      _isPlaying = false;
      _playbackError = _isOffline
          ? 'Offline: "${song.title}" is not downloaded'
          : 'Could not load "${song.title}"';
    }

    _isLoading = false;
    _syncNotification();
    notifyListeners();

    // 4. Autoplay: automatically queue up similar songs when online
    if (autoRecommend && _queue.length <= 1 && !_isOffline && _playbackError == null) {
      _populateAutoplayQueue(resolved);
    }
  }

  /// Automatically fetches similar songs by artist/genre and appends to the queue
  Future<void> _populateAutoplayQueue(Song seedSong) async {
    if (_isFetchingAutoplay) return;
    _isFetchingAutoplay = true;

    try {
      final results = await SaavnService.getRecommendations(seedSong, quality: _audioQuality);

      final newTracks = results.where((item) {
        final alreadyInQueue = _queue.any((q) => Song.isSameTrack(q, item));
        return !alreadyInQueue;
      }).toList();

      if (newTracks.isNotEmpty) {
        _queue.addAll(newTracks.take(15));
        _audioHandler?.syncQueue(_queue);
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
    _displayLyricLines = lyrics.syncedLines;
    _isLoadingLyrics = false;
    _audioHandler?.refreshLyrics();
    notifyListeners();

    if (_lyricsLanguage != 'original' && lyrics.hasSynced) {
      await _applyLyricsLanguage(_lyricsLanguage);
    }
  }

  Future<void> setLyricsLanguage(String lang) async {
    if (_lyricsLanguage == lang) return;
    _lyricsLanguage = lang;
    notifyListeners();

    await _applyLyricsLanguage(lang);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('aura_lyrics_lang', lang);
  }

  Future<void> _applyLyricsLanguage(String lang) async {
    if (_currentLyrics == null || !_currentLyrics!.hasSynced || _currentSong == null) {
      _displayLyricLines = _currentLyrics?.syncedLines ?? [];
      notifyListeners();
      return;
    }

    if (lang == 'original') {
      _displayLyricLines = _currentLyrics!.syncedLines;
      _audioHandler?.refreshLyrics();
      notifyListeners();
      return;
    }

    _isTranslatingLyrics = true;
    notifyListeners();

    try {
      final transformed = await LyricsTranslationService.transform(
        songId: _currentSong!.id,
        lines: _currentLyrics!.syncedLines,
        targetLang: lang,
      );
      _displayLyricLines = transformed;
    } catch (_) {
      _displayLyricLines = _currentLyrics!.syncedLines;
    } finally {
      _isTranslatingLyrics = false;
      _audioHandler?.refreshLyrics();
      notifyListeners();
    }
  }

  Future<void> _initAudioSession() async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS || Platform.isMacOS)) return;
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      _audioSession = session;

      _noisySub = session.becomingNoisyEventStream.listen((_) {
        if (_isPlaying) {
          pause();
        }
      });

      _interruptionSub = session.interruptionEventStream.listen((event) {
        if (event.begin) {
          switch (event.type) {
            case AudioInterruptionType.duck:
              _player.setVolume(0.3);
              break;
            case AudioInterruptionType.pause:
            case AudioInterruptionType.unknown:
              if (_isPlaying) {
                _resumeAfterInterruption = event.type == AudioInterruptionType.pause;
                pause();
              }
              break;
          }
        } else {
          switch (event.type) {
            case AudioInterruptionType.duck:
              _player.setVolume(1.0);
              break;
            case AudioInterruptionType.pause:
              if (_resumeAfterInterruption) {
                _resumeAfterInterruption = false;
                play();
              }
              break;
            case AudioInterruptionType.unknown:
              _resumeAfterInterruption = false;
              break;
          }
        }
      });
    } catch (e) {
      debugPrint('AudioSession init error: $e');
    }
  }

  Future<bool> _setAudioSessionActive(bool active) async {
    if (_audioSessionInit != null) {
      await _audioSessionInit;
    }
    if (_audioSession == null) return true;
    try {
      return await _audioSession!.setActive(active);
    } catch (_) {
      return true;
    }
  }

  Future<void> play() async {
    if (_currentSong == null) return;
    _resumeAfterInterruption = false;
    final granted = await _setAudioSessionActive(true);
    if (!granted) return;
    await _player.resume();
    if (!kIsWeb && Platform.isAndroid && _audioHandler != null) {
      unawaited(AudioService.androidForceEnableMediaButtons());
    }
    _isPlaying = true;
    _syncNotification();
    notifyListeners();
  }

  Future<void> pause() async {
    if (_currentSong == null) return;
    _resumeAfterInterruption = false;
    try {
      await _player.pause();
    } catch (_) {}
    _isPlaying = false;
    _syncNotification();
    notifyListeners();
  }

  Future<void> stop() async {
    _resumeAfterInterruption = false;
    await _player.stop();
    await _setAudioSessionActive(false);
    _isPlaying = false;
    _position = Duration.zero;
    _syncNotification();
    notifyListeners();
  }

  Future<void> togglePlayPause() async {
    if (_isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  Future<void> seek(Duration position) async {
    await _player.seek(position);
    _position = position;
    _syncNotification();
  }

  Future<void> next() async {
    if (_queue.isEmpty) return;

    if (_isOffline) {
      // Find next downloaded song in queue
      for (int offset = 1; offset <= _queue.length; offset++) {
        final candidateIdx = (_currentIndex + offset) % _queue.length;
        if (isDownloaded(_queue[candidateIdx].id)) {
          _currentIndex = candidateIdx;
          await playSong(_queue[candidateIdx], queue: _queue, index: candidateIdx, autoRecommend: false);
          return;
        }
      }
      // Fallback to downloadedSongs if none in current queue
      if (_downloadedSongs.isNotEmpty) {
        await playSong(_downloadedSongs.first, queue: _downloadedSongs, index: 0, autoRecommend: false);
        return;
      }
    }

    if (_isShuffle && _queue.length > 1) {
      final nextIdx = (DateTime.now().millisecondsSinceEpoch) % _queue.length;
      playSong(_queue[nextIdx], queue: _queue, index: nextIdx, autoRecommend: false);
      return;
    }

    if (_currentIndex + 1 < _queue.length) {
      _currentIndex++;
      playSong(_queue[_currentIndex], queue: _queue, index: _currentIndex, autoRecommend: false);

      // Approaching end of queue: fetch more recommended tracks proactively
      if (_queue.length - _currentIndex <= 3 && _currentSong != null && !_isOffline) {
        _populateAutoplayQueue(_currentSong!);
      }
    } else {
      // End of queue reached: fetch more autoplay tracks dynamically!
      if (_currentSong != null && !_isOffline) {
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

  Future<void> previous() async {
    if (_queue.isEmpty) return;
    if (_position.inSeconds > 3) {
      await seek(Duration.zero);
      return;
    }
    if (_isOffline) {
      for (int offset = 1; offset <= _queue.length; offset++) {
        final candidateIdx = (_currentIndex - offset + _queue.length) % _queue.length;
        if (isDownloaded(_queue[candidateIdx].id)) {
          _currentIndex = candidateIdx;
          await playSong(_queue[candidateIdx], queue: _queue, index: candidateIdx, autoRecommend: false);
          return;
        }
      }
    }
    if (_currentIndex - 1 >= 0) {
      _currentIndex--;
      await playSong(_queue[_currentIndex], queue: _queue, index: _currentIndex);
    } else {
      await seek(Duration.zero);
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
    final idx = _likedSongs.indexWhere((s) => Song.isSameTrack(s, song));
    if (idx >= 0) {
      _likedSongs.removeAt(idx);
    } else {
      _likedSongs.insert(0, song);
    }
    StorageService.saveLikedSongs(_likedSongs);
    notifyListeners();
  }

  void _addToRecent(Song song) {
    _recentSongs.removeWhere((s) => Song.isSameTrack(s, song));
    _recentSongs.insert(0, song);
    if (_recentSongs.length > 30) {
      _recentSongs = _recentSongs.sublist(0, 30);
    }
    StorageService.saveRecentSongs(_recentSongs);
    StorageService.incrementPlayCount(song).then((updated) {
      _mostPlayedSongs = Song.deduplicate(updated);
      notifyListeners();
    });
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

  /// Merges synced Spotify playlists and/or liked songs without duplicating local entries.
  Future<int> mergeSpotifyLibrary({
    List<Playlist>? spotifyPlaylists,
    List<Song>? spotifyLikedSongs,
  }) async {
    int addedCount = 0;

    if (spotifyPlaylists != null && spotifyPlaylists.isNotEmpty) {
      for (final incoming in spotifyPlaylists) {
        final idx = _playlists.indexWhere((p) => p.id == incoming.id);
        if (idx >= 0) {
          _playlists[idx] = incoming;
        } else {
          _playlists.insert(0, incoming);
        }
        addedCount++;
      }
      await StorageService.savePlaylists(_playlists);
    }

    if (spotifyLikedSongs != null && spotifyLikedSongs.isNotEmpty) {
      final before = _likedSongs.length;
      _likedSongs = Song.deduplicate([...spotifyLikedSongs, ..._likedSongs]);
      addedCount += (_likedSongs.length - before).clamp(0, spotifyLikedSongs.length);
      await StorageService.saveLikedSongs(_likedSongs);
    }

    notifyListeners();
    return addedCount;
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

  /// Creates a new custom playlist
  Future<Playlist> createPlaylist(String name, {String cover = ''}) async {
    final newPlaylist = Playlist(
      id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim().isEmpty ? 'My Playlist' : name.trim(),
      cover: cover.trim(),
      tracks: [],
    );
    _playlists.insert(0, newPlaylist);
    await StorageService.savePlaylists(_playlists);
    notifyListeners();
    return newPlaylist;
  }

  /// Adds a song to a specific playlist
  Future<bool> addSongToPlaylist(String playlistId, Song song) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return false;

    final target = _playlists[idx];
    if (target.tracks.any((t) => Song.isSameTrack(t, song))) {
      return false; // Already in playlist
    }

    final updatedTracks = List<Song>.from(target.tracks)..add(song);
    final updatedCover = target.cover.isEmpty && song.image.isNotEmpty ? song.image : target.cover;

    _playlists[idx] = Playlist(
      id: target.id,
      name: target.name,
      cover: updatedCover,
      tracks: updatedTracks,
    );

    await StorageService.savePlaylists(_playlists);
    notifyListeners();
    return true;
  }

  /// Removes a song from a specific playlist
  Future<void> removeSongFromPlaylist(String playlistId, String songId) async {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx == -1) return;

    final target = _playlists[idx];
    final updatedTracks = target.tracks.where((t) => t.id != songId).toList();

    _playlists[idx] = Playlist(
      id: target.id,
      name: target.name,
      cover: target.cover,
      tracks: updatedTracks,
    );

    await StorageService.savePlaylists(_playlists);
    notifyListeners();
  }

  /// Imports playlist from YouTube or YouTube Music
  Future<bool> importYouTubePlaylist(String url) async {
    final playlist = await YouTubeService.fetchPlaylist(url);
    if (playlist != null && playlist.tracks.isNotEmpty) {
      _playlists.insert(0, playlist);
      await StorageService.savePlaylists(_playlists);
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Imports playlist or album from JioSaavn
  Future<bool> importJioSaavnPlaylist(String url) async {
    final playlist = await SaavnService.fetchPlaylistOrAlbum(url, quality: _audioQuality);
    if (playlist != null && playlist.tracks.isNotEmpty) {
      _playlists.insert(0, playlist);
      await StorageService.savePlaylists(_playlists);
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Imports a shared Aura Music playlist link
  Future<void> importAuraPlaylist(Playlist playlist) async {
    _playlists.insert(0, playlist);
    await StorageService.savePlaylists(_playlists);
    notifyListeners();
  }

  /// Downloads a song to device storage for offline playback
  Future<bool> downloadSong(Song song, {void Function(double)? onProgress}) async {
    final downloaded = await DownloadService.downloadSong(song, onProgress: onProgress);
    if (downloaded != null && downloaded.localFilePath != null) {
      _downloadedSongs.removeWhere((s) => s.id == song.id);
      _downloadedSongs.insert(0, downloaded);
      await StorageService.saveDownloadedSongs(_downloadedSongs);

      if (_currentSong?.id == song.id) {
        _currentSong = downloaded;
      }
      for (int i = 0; i < _queue.length; i++) {
        if (_queue[i].id == song.id) {
          _queue[i] = downloaded;
        }
      }

      notifyListeners();
      return true;
    }
    return false;
  }

  /// Removes downloaded offline song
  Future<void> deleteDownloadedSong(Song song) async {
    await DownloadService.deleteSong(song);
    _downloadedSongs.removeWhere((s) => s.id == song.id);
    await StorageService.saveDownloadedSongs(_downloadedSongs);

    if (_currentSong?.id == song.id) {
      _currentSong = _currentSong?.copyWith(localFilePath: null);
    }
    for (int i = 0; i < _queue.length; i++) {
      if (_queue[i].id == song.id) {
        _queue[i] = _queue[i].copyWith(localFilePath: null);
      }
    }

    notifyListeners();
  }

  Future<void> setAudioQuality(String quality) async {
    _audioQuality = quality;
    await StorageService.saveAudioQuality(quality);
    notifyListeners();
  }

  // ==================== SPEED DIAL ====================

  Future<void> togglePinSong(Song song) async {
    final key = 'song:${song.id}';
    final existingIdx = _pinnedDials.indexWhere((d) => d.key == key);
    if (existingIdx >= 0) {
      _pinnedDials.removeAt(existingIdx);
    } else {
      _pinnedDials.insert(
        0,
        DialItem(
          id: song.id,
          type: DialItemType.song,
          title: song.title,
          subtitle: song.artist,
          image: song.image,
          payload: song.toJson(),
        ),
      );
      if (_pinnedDials.length > 18) {
        _pinnedDials = _pinnedDials.sublist(0, 18);
      }
    }
    await StorageService.savePinnedDials(_pinnedDials);
    notifyListeners();
  }

  Future<void> togglePinPlaylist(Playlist playlist) async {
    final key = 'playlist:${playlist.id}';
    final existingIdx = _pinnedDials.indexWhere((d) => d.key == key);
    if (existingIdx >= 0) {
      _pinnedDials.removeAt(existingIdx);
    } else {
      final cover = playlist.cover.isNotEmpty
          ? playlist.cover
          : (playlist.tracks.isNotEmpty ? playlist.tracks.first.image : '');
      _pinnedDials.insert(
        0,
        DialItem(
          id: playlist.id,
          type: DialItemType.playlist,
          title: playlist.name,
          subtitle: '${playlist.tracks.length} tracks',
          image: cover,
        ),
      );
      if (_pinnedDials.length > 18) {
        _pinnedDials = _pinnedDials.sublist(0, 18);
      }
    }
    await StorageService.savePinnedDials(_pinnedDials);
    notifyListeners();
  }

  Future<void> unpinDialItem(String key) async {
    _pinnedDials.removeWhere((d) => d.key == key);
    await StorageService.savePinnedDials(_pinnedDials);
    notifyListeners();
  }

  Future<void> moveDialItem(int fromIndex, int toIndex) async {
    if (fromIndex < 0 ||
        fromIndex >= _pinnedDials.length ||
        toIndex < 0 ||
        toIndex >= _pinnedDials.length ||
        fromIndex == toIndex) {
      return;
    }
    final item = _pinnedDials.removeAt(fromIndex);
    _pinnedDials.insert(toIndex, item);
    await StorageService.savePinnedDials(_pinnedDials);
    notifyListeners();
  }

  List<ArtistSummary> get topArtists {
    final counts = <String, int>{};
    final images = <String, String>{};
    final displayNames = <String, String>{};

    void recordSong(Song song, int weight) {
      final parts = song.artist.split(RegExp(r'[,&]|feat\.|ft\.', caseSensitive: false));
      for (final raw in parts) {
        final name = raw.trim();
        if (name.isEmpty ||
            name.toLowerCase() == 'unknown artist' ||
            name.toLowerCase() == 'various artists') {
          continue;
        }
        final k = name.toLowerCase();
        counts[k] = (counts[k] ?? 0) + weight;
        displayNames.putIfAbsent(k, () => name);
        if ((images[k]?.isEmpty ?? true) && song.image.isNotEmpty) {
          images[k] = song.image;
        }
      }
    }

    for (final s in _mostPlayedSongs) {
      recordSong(s, 3);
    }
    for (final s in _likedSongs) {
      recordSong(s, 2);
    }
    for (final s in _recentSongs) {
      recordSong(s, 2);
    }
    for (final pl in _playlists) {
      for (final s in pl.tracks) {
        recordSong(s, 1);
      }
    }

    final sortedKeys = counts.keys.toList()
      ..sort((a, b) => (counts[b] ?? 0).compareTo(counts[a] ?? 0));

    return sortedKeys.take(12).map((k) {
      return ArtistSummary(
        name: displayNames[k] ?? k,
        image: images[k] ?? '',
        trackCount: counts[k] ?? 1,
      );
    }).toList();
  }

  // ==================== DISCOVERY (FEELING LUCKY & MOODS) ====================

  Future<Song?> playFeelingLucky() async {
    final pool = <Song>[
      ..._likedSongs,
      ..._mostPlayedSongs,
      ..._recentSongs,
      for (final pl in _playlists) ...pl.tracks,
    ];
    final deduped = Song.deduplicate(pool);
    if (deduped.isEmpty) return null;
    final rng = math.Random();
    deduped.shuffle(rng);
    final seed = deduped.first;
    await playSong(seed, queue: deduped.take(25).toList(), index: 0);
    return seed;
  }

  Future<bool> playMoodMix(String mood) async {
    final queryMap = <String, String>{
      'Workout': 'workout gym high energy hits',
      'Energize': 'upbeat energetic party hits',
      'Feel good': 'feel good happy vibes',
      'Relax': 'chill relaxing acoustic lofi',
      'Autoplay': 'trending top hits',
    };
    final query = queryMap[mood] ?? mood;
    try {
      final results = await SaavnService.search(query, quality: _audioQuality);
      if (results.isNotEmpty) {
        await playSong(results.first, queue: results, index: 0);
        return true;
      }
    } catch (_) {}
    final fallback = await playFeelingLucky();
    return fallback != null;
  }

  // ==================== REAL-TIME AUDIO EFFECTS ====================

  Future<void> setPlaybackSpeed(double speed) async {
    _playbackSpeed = speed.clamp(0.5, 2.0);
    try {
      await _player.setPlaybackRate(_playbackSpeed);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setSpatialBalance(double balance) async {
    _spatialBalance = balance.clamp(-1.0, 1.0);
    if (!_is8DEnabled) {
      try {
        await _player.setBalance(_spatialBalance);
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> toggle8D(bool enabled) async {
    _is8DEnabled = enabled;
    _spatialTimer?.cancel();
    _spatialTimer = null;
    if (enabled) {
      _spatialTimer = Timer.periodic(const Duration(milliseconds: 90), (_) async {
        if (!_isPlaying) return;
        _spatialPhase += 0.09;
        final pan = math.sin(_spatialPhase) * 0.85;
        _spatialBalance = pan;
        try {
          await _player.setBalance(pan);
        } catch (_) {}
      });
    } else {
      _spatialBalance = 0.0;
      try {
        await _player.setBalance(0.0);
      } catch (_) {}
    }
    notifyListeners();
  }

  void setEffectsLocked(bool locked) {
    _effectsLocked = locked;
    notifyListeners();
  }

  Future<void> applyEffectPreset(String preset) async {
    switch (preset) {
      case 'Slowed':
        await setPlaybackSpeed(0.84);
        break;
      case 'Nightcore':
        await setPlaybackSpeed(1.24);
        break;
      case 'Podcast':
        await setPlaybackSpeed(1.15);
        await toggle8D(false);
        break;
      case '8D Space':
        await setPlaybackSpeed(0.95);
        await toggle8D(true);
        break;
      default:
        await resetAudioEffects();
        break;
    }
  }

  Future<void> resetAudioEffects() async {
    _playbackSpeed = 1.0;
    _is8DEnabled = false;
    _spatialBalance = 0.0;
    _spatialTimer?.cancel();
    _spatialTimer = null;
    try {
      await _player.setPlaybackRate(1.0);
      await _player.setBalance(0.0);
    } catch (_) {}
    notifyListeners();
  }

  @override
  void dispose() {
    _spatialTimer?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    _stateSub?.cancel();
    _completeSub?.cancel();
    _noisySub?.cancel();
    _interruptionSub?.cancel();
    _player.dispose();
    super.dispose();
  }
}
