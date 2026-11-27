import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:audio_service/audio_service.dart';

import 'providers/music_provider.dart';
import 'screens/home_screen.dart';
import 'screens/search_screen.dart';
import 'screens/library_screen.dart';
import 'screens/downloads_screen.dart';
import 'widgets/mini_player.dart';
import 'widgets/floating_glass_nav_bar.dart';
import 'widgets/update_dialog.dart';
import 'services/update_service.dart';
import 'services/aura_audio_handler.dart';

AuraAudioHandler? audioHandler;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF0B0E14),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Initialize Android/iOS Notification Player, Lock Screen Scrubber & Android Auto MediaBrowser
  if (!kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS)) {
    try {
      audioHandler = await AudioService.init(
        builder: () => AuraAudioHandler(),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.auramusic.aura_music.channel.audio',
          androidNotificationChannelName: 'Aura Music Playback',
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
          androidShowNotificationBadge: true,
          androidNotificationIcon: 'mipmap/ic_launcher',
        ),
      );
    } catch (e) {
      debugPrint('AudioService init bypassed: $e');
    }
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => MusicProvider(audioHandler: audioHandler)),
      ],
      child: const AuraMusicApp(),
    ),
  );
}

class AuraMusicApp extends StatelessWidget {
  const AuraMusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Aura Music',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0B0E14),
        primaryColor: const Color(0xFF10B981),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF10B981),
          secondary: Color(0xFF8B5CF6),
          surface: Color(0xFF161B26),
        ),
        fontFamily: GoogleFonts.inter().fontFamily,
      ),
      home: const MainNavigationShell(),
    );
  }
}

class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({super.key});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAutoUpdate();
    });
  }

  Future<void> _checkAutoUpdate() async {
    // Delay slightly for smooth launch
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    try {
      final info = await UpdateService.checkForUpdate();
      if (mounted && info.hasUpdate) {
        UpdateDialog.show(context, info);
      }
    } catch (_) {}
  }

  final List<Widget> _screens = const [
    HomeScreen(),
    SearchScreen(),
    LibraryScreen(),
    DownloadsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final isOffline = context.select<MusicProvider, bool>((p) => p.isOffline);
    final safeIndex = (!isOffline && _currentIndex > 2) ? 0 : _currentIndex;

    return Scaffold(
      backgroundColor: const Color(0xFF0B0E14),
      extendBody: true,
      body: IndexedStack(
        index: safeIndex,
        children: _screens,
      ),
      bottomSheet: Container(
        color: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MiniPlayer(),
            FloatingGlassNavBar(
              currentIndex: safeIndex,
              showDownloads: isOffline,
              onTap: (index) {
                setState(() => _currentIndex = index);
              },
            ),
          ],
        ),
      ),
    );
  }
}
