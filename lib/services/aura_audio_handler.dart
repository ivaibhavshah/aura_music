import 'dart:async';
import 'package:audio_service/audio_service.dart';
import '../models/song.dart';
import '../models/playlist.dart';
import '../models/lyric_line.dart';

class AuraAudioHandler extends BaseAudioHandler with SeekHandler {
  static const Set<MediaAction> _defaultSystemActions = {
    MediaAction.play,
    MediaAction.pause,
    MediaAction.playPause,
    MediaAction.stop,
    MediaAction.skipToNext,
    MediaAction.skipToPrevious,
    MediaAction.seek,
    MediaAction.seekForward,
    MediaAction.seekBackward,
  };

  // Callbacks hooked to MusicProvider
  Future<void> Function()? onPlay;
  Future<void> Function()? onPause;
  Future<void> Function()? onPlayPause;
  Future<void> Function()? onStop;
  Future<void> Function()? onNext;
  Future<void> Function()? onPrevious;
  Future<void> Function(Duration)? onSeek;
  Future<void> Function(String mediaId)? onPlayMediaId;
  Future<void> Function(int index)? onSkipToQueueItem;
  List<Playlist> Function()? getPlaylists;
  List<Song> Function()? getLikedSongs;
  List<Song> Function()? getRecentSongs;
  List<Song> Function()? getMostPlayedSongs;
  List<Song> Function()? getDownloadedSongs;
  List<Song> Function()? getQueueSongs;
  Song? Function()? getCurrentSong;
  List<LyricLine> Function()? getLyricsLines;
  String? Function()? getPlainLyrics;

  static const String _rootHomeId = 'aa_home';
  static const String _rootLibraryId = 'aa_library';
  static const String _rootQueueId = 'aa_queue';
  static const String _rootLyricsId = 'aa_lyrics';
  static const String _likedId = 'aa_liked';
  static const String _downloadsId = 'aa_downloads';

  static Uri _drawableUri(String name) =>
      Uri.parse('android.resource://com.auramusic.aura_music/drawable/$name');

  static const Map<String, dynamic> _contentStyleExtras = {
    'android.media.browse.CONTENT_STYLE_SUPPORTED': true,
    'android.media.browse.CONTENT_STYLE_BROWSABLE_HINT': 2,
    'android.media.browse.CONTENT_STYLE_PLAYABLE_HINT': 1,
  };

  String? _lastMediaKey;

  AuraAudioHandler() {
    _initInitialState();
  }

  void _initInitialState() {
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: _defaultSystemActions,
        androidCompactActionIndices: const [0, 1, 2],
        processingState: AudioProcessingState.idle,
        playing: false,
        speed: 0.0,
        updatePosition: Duration.zero,
      ),
    );
  }

  /// Updates Android System Notification & Lock Screen Scrubber
  void updateMediaNotification({
    required Song song,
    required bool isPlaying,
    required Duration position,
    required Duration duration,
  }) {
    final resolvedDuration =
        duration.inSeconds > 0 ? duration : Duration(seconds: song.duration);
    final mediaKey =
        '${song.id}|${song.title}|${song.artist}|${resolvedDuration.inSeconds}|${song.image}';

    if (_lastMediaKey != mediaKey) {
      _lastMediaKey = mediaKey;
      Uri? artUri;
      if (song.image.isNotEmpty) {
        try {
          artUri = Uri.parse(song.image);
        } catch (_) {}
      }

      mediaItem.add(
        MediaItem(
          id: song.id.isNotEmpty ? song.id : song.title,
          album: song.album.isNotEmpty ? song.album : 'Aura Music',
          title: song.title,
          artist: song.artist,
          duration: resolvedDuration,
          artUri: artUri,
          displayTitle: song.title,
          displaySubtitle: song.artist,
          displayDescription: song.album,
        ),
      );
    }

    // 2. Update Playback State (Controls, Seek position, Playing status)
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          isPlaying ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: _defaultSystemActions,
        androidCompactActionIndices: const [0, 1, 2],
        processingState: AudioProcessingState.ready,
        playing: isPlaying,
        speed: isPlaying ? 1.0 : 0.0,
        updatePosition: position,
      ),
    );
  }

  @override
  Future<void> play() async {
    if (onPlay != null) {
      await onPlay!();
    }
  }

  @override
  Future<void> pause() async {
    if (onPause != null) {
      await onPause!();
    }
  }

  @override
  Future<void> stop() async {
    if (onStop != null) {
      await onStop!();
    }
    playbackState.add(playbackState.value.copyWith(
      processingState: AudioProcessingState.idle,
      playing: false,
    ));
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) async {
    if (onSeek != null) {
      await onSeek!(position);
    }
    playbackState.add(playbackState.value.copyWith(
      updatePosition: position,
    ));
  }

  @override
  Future<void> click([MediaButton button = MediaButton.media]) async {
    switch (button) {
      case MediaButton.media:
        if (onPlayPause != null) {
          await onPlayPause!();
        } else {
          await super.click(button);
        }
        break;
      case MediaButton.next:
        await skipToNext();
        break;
      case MediaButton.previous:
        await skipToPrevious();
        break;
    }
  }

  @override
  Future<void> skipToNext() async {
    if (onNext != null) {
      await onNext!();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (onPrevious != null) {
      await onPrevious!();
    }
  }

  @override
  Future<void> fastForward() async {
    final maxDur = mediaItem.value?.duration;
    var target = playbackState.value.position + const Duration(seconds: 10);
    if (maxDur != null && maxDur > Duration.zero && target > maxDur) {
      target = maxDur;
    }
    await seek(target);
  }

  @override
  Future<void> rewind() async {
    var target = playbackState.value.position - const Duration(seconds: 10);
    if (target < Duration.zero) {
      target = Duration.zero;
    }
    await seek(target);
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (onSkipToQueueItem != null) {
      await onSkipToQueueItem!(index);
    }
  }

  void syncQueue(List<Song> songs) {
    queue.add(
      songs
          .map(
            (s) => MediaItem(
              id: s.id.isNotEmpty ? s.id : s.title,
              title: s.title,
              artist: s.artist,
              album: s.album.isNotEmpty ? s.album : 'Aura Music',
              duration: Duration(seconds: s.duration),
              artUri: _parseUri(s.image),
              playable: true,
            ),
          )
          .toList(),
    );
  }

  Uri? _parseUri(String raw) {
    if (raw.isEmpty) return null;
    try {
      return Uri.parse(raw);
    } catch (_) {
      return null;
    }
  }

  MediaItem _songToMediaItem(
    Song t, {
    required String id,
    required String album,
    String? groupTitle,
  }) {
    return MediaItem(
      id: id,
      title: t.title,
      artist: t.artist,
      album: album,
      duration: Duration(seconds: t.duration),
      artUri: _parseUri(t.image) ?? _drawableUri('ic_aa_playlist'),
      playable: true,
      extras: groupTitle == null
          ? null
          : {'android.media.browse.CONTENT_STYLE_GROUP_TITLE_HINT': groupTitle},
    );
  }

  String _formatTimestamp(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  // --- Android Auto MediaBrowserService implementation ---

  @override
  Future<List<MediaItem>> getChildren(String parentMediaId, [Map<String, dynamic>? options]) async {
    final playlists = getPlaylists?.call() ?? const <Playlist>[];
    final liked = getLikedSongs?.call() ?? const <Song>[];
    final recent = getRecentSongs?.call() ?? const <Song>[];
    final mostPlayed = getMostPlayedSongs?.call() ?? const <Song>[];
    final downloads = getDownloadedSongs?.call() ?? const <Song>[];
    final queueSongs = getQueueSongs?.call() ?? const <Song>[];
    final currentSong = getCurrentSong?.call();

    if (parentMediaId == AudioService.browsableRootId || parentMediaId == 'root') {
      return [
        MediaItem(
          id: _rootHomeId,
          title: 'Home',
          artist: 'Jump back in & playlists',
          playable: false,
          artUri: _drawableUri('ic_aa_home'),
          extras: _contentStyleExtras,
        ),
        MediaItem(
          id: _rootLibraryId,
          title: 'Your Library',
          artist: 'Liked, downloads & playlists',
          playable: false,
          artUri: _drawableUri('ic_aa_library'),
          extras: _contentStyleExtras,
        ),
        MediaItem(
          id: _rootQueueId,
          title: 'Up Next',
          artist: '${queueSongs.length} tracks in queue',
          playable: false,
          artUri: _drawableUri('ic_aa_queue'),
          extras: _contentStyleExtras,
        ),
        MediaItem(
          id: _rootLyricsId,
          title: 'Lyrics',
          artist: currentSong?.title ?? 'Current track lyrics',
          playable: false,
          artUri: _drawableUri('ic_aa_lyrics'),
          extras: _contentStyleExtras,
        ),
      ];
    }

    if (parentMediaId == _rootHomeId) {
      final items = <MediaItem>[];
      for (final song in recent.take(8)) {
        items.add(_songToMediaItem(
          song,
          id: 'recent:${song.id}',
          album: song.album.isNotEmpty ? song.album : 'Recently Played',
          groupTitle: 'Jump Back In',
        ));
      }
      for (final song in mostPlayed.take(8)) {
        items.add(_songToMediaItem(
          song,
          id: 'most_played:${song.id}',
          album: song.album.isNotEmpty ? song.album : 'On Repeat',
          groupTitle: 'On Repeat • Most Played',
        ));
      }
      for (final pl in playlists) {
        items.add(MediaItem(
          id: pl.id,
          title: pl.name,
          artist: '${pl.tracks.length} tracks',
          playable: false,
          artUri: _parseUri(pl.cover) ?? _drawableUri('ic_aa_playlist'),
          extras: {
            ..._contentStyleExtras,
            'android.media.browse.CONTENT_STYLE_GROUP_TITLE_HINT': 'Your Playlists',
          },
        ));
      }
      return items;
    }

    if (parentMediaId == _rootLibraryId) {
      final items = <MediaItem>[
        MediaItem(
          id: _likedId,
          title: 'Liked Songs',
          artist: '${liked.length} tracks',
          playable: false,
          artUri: (liked.isNotEmpty ? _parseUri(liked.first.image) : null) ??
              _drawableUri('ic_aa_liked'),
          extras: _contentStyleExtras,
        ),
        MediaItem(
          id: _downloadsId,
          title: 'Downloads',
          artist: '${downloads.length} offline tracks',
          playable: false,
          artUri: (downloads.isNotEmpty ? _parseUri(downloads.first.image) : null) ??
              _drawableUri('ic_aa_downloads'),
          extras: _contentStyleExtras,
        ),
      ];
      for (final pl in playlists) {
        items.add(MediaItem(
          id: pl.id,
          title: pl.name,
          artist: '${pl.tracks.length} tracks',
          playable: false,
          artUri: _parseUri(pl.cover) ?? _drawableUri('ic_aa_playlist'),
          extras: {
            ..._contentStyleExtras,
            'android.media.browse.CONTENT_STYLE_GROUP_TITLE_HINT': 'Playlists',
          },
        ));
      }
      return items;
    }

    if (parentMediaId == _likedId) {
      return liked
          .map((t) => _songToMediaItem(t, id: 'liked:${t.id}', album: 'Liked Songs'))
          .toList();
    }

    if (parentMediaId == _downloadsId) {
      return downloads
          .map((t) => _songToMediaItem(t, id: 'downloads:${t.id}', album: 'Downloads'))
          .toList();
    }

    if (parentMediaId == _rootQueueId) {
      return [
        for (int i = 0; i < queueSongs.length; i++)
          _songToMediaItem(
            queueSongs[i],
            id: 'queue:$i:${queueSongs[i].id}',
            album: queueSongs[i].album.isNotEmpty ? queueSongs[i].album : 'Up Next',
          ),
      ];
    }

    if (parentMediaId == _rootLyricsId) {
      final lyricsIcon = _drawableUri('ic_aa_lyrics');
      if (currentSong == null) {
        return [
          MediaItem(
            id: 'lyric_empty',
            title: 'No song playing',
            artist: 'Play a song to view lyrics',
            playable: false,
            artUri: lyricsIcon,
          ),
        ];
      }
      final synced = getLyricsLines?.call() ?? const <LyricLine>[];
      if (synced.isNotEmpty) {
        return [
          for (int i = 0; i < synced.length; i++)
            MediaItem(
              id: 'lyric_$i',
              title: synced[i].text,
              artist: _formatTimestamp(synced[i].time),
              playable: false,
              artUri: lyricsIcon,
            ),
        ];
      }
      final plain = getPlainLyrics?.call() ?? '';
      final plainLines = plain
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
      if (plainLines.isNotEmpty) {
        return [
          for (int i = 0; i < plainLines.length; i++)
            MediaItem(
              id: 'lyric_plain_$i',
              title: plainLines[i],
              artist: currentSong.title,
              playable: false,
              artUri: lyricsIcon,
            ),
        ];
      }
      return [
        MediaItem(
          id: 'lyric_none',
          title: 'No lyrics available',
          artist: '${currentSong.title} • ${currentSong.artist}',
          playable: false,
          artUri: lyricsIcon,
        ),
      ];
    }

    final matching = playlists.where((p) => p.id == parentMediaId);
    if (matching.isEmpty) return [];
    final pl = matching.first;
    return pl.tracks
        .map((t) => _songToMediaItem(t, id: 'pl:${pl.id}:${t.id}', album: pl.name))
        .toList();
  }

  @override
  Future<void> playFromMediaId(String mediaId, [Map<String, dynamic>? extras]) async {
    if (onPlayMediaId != null) {
      await onPlayMediaId!(mediaId);
    }
  }
}
