import 'dart:async';
import 'package:audio_service/audio_service.dart';
import '../models/song.dart';
import '../models/playlist.dart';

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
  List<Playlist> Function()? getPlaylists;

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

  // --- Android Auto MediaBrowserService implementation ---

  @override
  Future<List<MediaItem>> getChildren(String parentMediaId, [Map<String, dynamic>? options]) async {
    if (getPlaylists == null) return [];
    final playlists = getPlaylists!();

    if (parentMediaId == AudioService.browsableRootId || parentMediaId == 'root') {
      // Return root categories / playlists for Android Auto car dashboard
      return playlists.map((p) {
        Uri? art;
        if (p.cover.isNotEmpty) {
          try { art = Uri.parse(p.cover); } catch (_) {}
        }
        return MediaItem(
          id: p.id,
          title: p.name,
          artist: '${p.tracks.length} tracks',
          playable: false,
          artUri: art,
        );
      }).toList();
    } else {
      // Return songs inside selected playlist
      final pl = playlists.firstWhere((p) => p.id == parentMediaId, orElse: () => playlists.first);
      return pl.tracks.map((t) {
        Uri? art;
        if (t.image.isNotEmpty) {
          try { art = Uri.parse(t.image); } catch (_) {}
        }
        return MediaItem(
          id: t.id,
          title: t.title,
          artist: t.artist,
          album: pl.name,
          duration: Duration(seconds: t.duration),
          artUri: art,
          playable: true,
        );
      }).toList();
    }
  }

  @override
  Future<void> playFromMediaId(String mediaId, [Map<String, dynamic>? extras]) async {
    if (onPlayMediaId != null) {
      await onPlayMediaId!(mediaId);
    }
  }
}
