import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aura_music/models/song.dart';
import 'package:aura_music/services/aura_audio_handler.dart';

void main() {
  group('AuraAudioHandler peripheral & media control tests', () {
    late AuraAudioHandler handler;
    late List<String> events;

    setUp(() {
      handler = AuraAudioHandler();
      events = [];
      handler.onPlay = () async => events.add('play');
      handler.onPause = () async => events.add('pause');
      handler.onPlayPause = () async => events.add('playPause');
      handler.onStop = () async => events.add('stop');
      handler.onNext = () async => events.add('next');
      handler.onPrevious = () async => events.add('previous');
      handler.onSeek = (pos) async => events.add('seek:${pos.inSeconds}');
    });

    test('Initial state advertises full transport systemActions', () {
      final state = handler.playbackState.value;
      expect(state.playing, isFalse);
      expect(state.speed, 0.0);
      expect(
        state.systemActions,
        containsAll([
          MediaAction.play,
          MediaAction.pause,
          MediaAction.playPause,
          MediaAction.stop,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        ]),
      );
    });

    test('Peripheral click events route to playPause, next, and previous', () async {
      await handler.click(MediaButton.media);
      await handler.click(MediaButton.next);
      await handler.click(MediaButton.previous);

      expect(events, ['playPause', 'next', 'previous']);
    });

    test('Explicit play, pause, and stop callbacks invoke distinct handlers', () async {
      await handler.play();
      await handler.pause();
      await handler.stop();

      expect(events, ['play', 'pause', 'stop']);
      expect(handler.playbackState.value.processingState, AudioProcessingState.idle);
      expect(handler.playbackState.value.playing, isFalse);
    });

    test('updateMediaNotification sets speed=1.0 when playing and 0.0 when paused', () async {
      final song = Song(
        id: 's1',
        title: 'Test Track',
        artist: 'Test Artist',
        album: 'Test Album',
        image: 'https://example.com/art.jpg',
        duration: 180,
      );

      final emittedItems = <MediaItem?>[];
      final sub = handler.mediaItem.listen(emittedItems.add);

      handler.updateMediaNotification(
        song: song,
        isPlaying: true,
        position: const Duration(seconds: 30),
        duration: const Duration(seconds: 180),
      );
      await Future<void>.delayed(Duration.zero);

      expect(handler.playbackState.value.playing, isTrue);
      expect(handler.playbackState.value.speed, 1.0);

      // Updating play/pause state for the same song should not re-emit mediaItem
      handler.updateMediaNotification(
        song: song,
        isPlaying: false,
        position: const Duration(seconds: 35),
        duration: const Duration(seconds: 180),
      );
      await Future<void>.delayed(Duration.zero);

      expect(handler.playbackState.value.playing, isFalse);
      expect(handler.playbackState.value.speed, 0.0);
      expect(emittedItems.whereType<MediaItem>().length, 1);

      await sub.cancel();
    });

    test('fastForward and rewind clamp within track duration', () async {
      final song = Song(
        id: 's2',
        title: 'Seek Track',
        artist: 'Artist',
        album: 'Album',
        image: '',
        duration: 25,
      );

      handler.updateMediaNotification(
        song: song,
        isPlaying: true,
        position: const Duration(seconds: 20),
        duration: const Duration(seconds: 25),
      );

      await handler.fastForward();
      expect(events.last, 'seek:25');

      handler.updateMediaNotification(
        song: song,
        isPlaying: true,
        position: const Duration(seconds: 5),
        duration: const Duration(seconds: 25),
      );

      await handler.rewind();
      expect(events.last, 'seek:0');
    });
  });
}
