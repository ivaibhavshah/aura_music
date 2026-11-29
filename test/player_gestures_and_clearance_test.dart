import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:aura_music/models/song.dart';
import 'package:aura_music/providers/music_provider.dart';
import 'package:aura_music/screens/now_playing_screen.dart';
import 'package:aura_music/widgets/mini_player.dart';

class _FakeMusicProvider extends ChangeNotifier implements MusicProvider {
  Song? _song;
  int nextCalls = 0;
  int previousCalls = 0;

  _FakeMusicProvider({Song? initialSong}) : _song = initialSong;

  @override
  Song? get currentSong => _song;

  @override
  bool get isPlaying => false;

  @override
  bool get isLoading => false;

  @override
  bool get isOffline => false;

  @override
  bool get isShuffle => false;

  @override
  bool get isRepeat => false;

  @override
  String? get playbackError => null;

  @override
  String get audioQuality => '320';

  @override
  Duration get position => const Duration(seconds: 15);

  @override
  Duration get duration => const Duration(seconds: 180);

  @override
  bool isLiked(String songId) => false;

  @override
  bool isDownloaded(String songId) => false;

  @override
  Future<void> next() async {
    nextCalls++;
  }

  @override
  Future<void> previous() async {
    previousCalls++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Song _testSong() => Song(
      id: 'song-1',
      title: 'Test Track',
      artist: 'Test Artist',
      album: 'Test Album',
      duration: 180,
      image: '',
    );

void main() {
  testWidgets('MiniPlayer supports horizontal swipe to change song', (tester) async {
    final fakeProvider = _FakeMusicProvider(initialSong: _testSong());

    await tester.pumpWidget(
      ChangeNotifierProvider<MusicProvider>.value(
        value: fakeProvider,
        child: const MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: MiniPlayer(),
            ),
          ),
        ),
      ),
    );

    final miniPlayer = find.byType(MiniPlayer);
    expect(miniPlayer, findsOneWidget);

    // Swipe left -> next()
    await tester.fling(miniPlayer, const Offset(-200, 0), 800);
    await tester.pumpAndSettle();
    expect(fakeProvider.nextCalls, 1);
    expect(fakeProvider.previousCalls, 0);

    // Swipe right -> previous()
    await tester.fling(miniPlayer, const Offset(200, 0), 800);
    await tester.pumpAndSettle();
    expect(fakeProvider.nextCalls, 1);
    expect(fakeProvider.previousCalls, 1);
  });

  testWidgets('NowPlayingScreen supports horizontal swipe to change song', (tester) async {
    final fakeProvider = _FakeMusicProvider(initialSong: _testSong());

    await tester.pumpWidget(
      ChangeNotifierProvider<MusicProvider>.value(
        value: fakeProvider,
        child: const MaterialApp(
          home: NowPlayingScreen(),
        ),
      ),
    );

    final artworkPlaceholder = find.byIcon(Icons.music_note);
    expect(artworkPlaceholder, findsOneWidget);

    // Swipe left -> next()
    await tester.fling(artworkPlaceholder, const Offset(-250, 0), 900);
    await tester.pumpAndSettle();
    expect(fakeProvider.nextCalls, 1);

    // Swipe right -> previous()
    await tester.fling(artworkPlaceholder, const Offset(250, 0), 900);
    await tester.pumpAndSettle();
    expect(fakeProvider.previousCalls, 1);
  });

  testWidgets('MiniPlayer.bottomClearance accounts for MiniPlayer, NavBar, and system padding', (tester) async {
    late double clearanceNoSongNoNav;
    late double clearanceNoSongWithNav;
    late double clearanceWithSongWithNav;
    late double clearanceWithSystemPadding;

    final providerNoSong = _FakeMusicProvider(initialSong: null);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(padding: EdgeInsets.only(bottom: 24)),
        child: ChangeNotifierProvider<MusicProvider>.value(
          value: providerNoSong,
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                clearanceNoSongNoNav = MiniPlayer.bottomClearance(context);
                clearanceNoSongWithNav = MiniPlayer.bottomClearance(context, includeNavBar: true);
                clearanceWithSystemPadding = MiniPlayer.bottomClearance(
                  context,
                  includeNavBar: true,
                  includeSystemPadding: true,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      ),
    );

    final providerWithSong = _FakeMusicProvider(initialSong: _testSong());
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(padding: EdgeInsets.only(bottom: 24)),
        child: ChangeNotifierProvider<MusicProvider>.value(
          value: providerWithSong,
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                clearanceWithSongWithNav = MiniPlayer.bottomClearance(context, includeNavBar: true);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      ),
    );

    expect(clearanceNoSongWithNav, greaterThan(clearanceNoSongNoNav));
    expect(clearanceWithSongWithNav, greaterThan(clearanceNoSongWithNav));
    expect(clearanceWithSystemPadding, clearanceNoSongWithNav + 24.0);
  });
}
