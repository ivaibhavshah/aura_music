import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../providers/spotify_account_provider.dart';
import '../providers/theme_provider.dart';
import '../services/spotify_session_service.dart';

/// In-app Spotify login WebView that automatically captures the `sp_dc`
/// session cookie via Android's native `CookieManager` after sign-in.
class SpotifyWebViewLoginScreen extends StatefulWidget {
  const SpotifyWebViewLoginScreen({super.key});

  @override
  State<SpotifyWebViewLoginScreen> createState() => _SpotifyWebViewLoginScreenState();
}

class _SpotifyWebViewLoginScreenState extends State<SpotifyWebViewLoginScreen> {
  static const Color _spotifyGreen = Color(0xFF1DB954);
  static const MethodChannel _cookieChannel =
      MethodChannel('com.auramusic.aura_music/cookies');
  static const String _loginUrl =
      'https://accounts.spotify.com/login?continue=https%3A%2F%2Fopen.spotify.com%2F';

  late final WebViewController _controller;
  int _progress = 0;
  bool _checkingCookie = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
          onPageFinished: (url) {
            if (url.contains('open.spotify.com') || url.contains('accounts.spotify.com')) {
              _tryCaptureSpDc();
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(_loginUrl));
  }

  Future<void> _tryCaptureSpDc({bool showFeedback = false}) async {
    if (_checkingCookie || _completed || !mounted) return;
    _checkingCookie = true;
    try {
      final rawCookies = await _cookieChannel.invokeMethod<String>(
        'getCookies',
        {'url': 'https://open.spotify.com'},
      );
      final spDc = rawCookies != null
          ? SpotifySessionService.extractSpDcCookie(rawCookies)
          : null;

      if (spDc != null && mounted) {
        final sp = context.read<SpotifyAccountProvider>();
        final ok = await sp.signInWithSpDc(spDc);
        if (ok && mounted) {
          _completed = true;
          Navigator.of(context).pop(true);
          return;
        }
      }

      if (showFeedback && mounted && !_completed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Not signed in yet. Complete Spotify login above first.'),
          ),
        );
      }
    } catch (e) {
      if (showFeedback && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not read login session: $e')),
        );
      }
    } finally {
      _checkingCookie = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeProvider.maybeWatch(context);

    return Scaffold(
      backgroundColor: theme.background,
      appBar: AppBar(
        backgroundColor: theme.surfaceColor,
        elevation: 0,
        iconTheme: IconThemeData(color: theme.textPrimary),
        title: Row(
          children: [
            const Icon(Icons.music_note_rounded, color: _spotifyGreen, size: 20),
            const SizedBox(width: 8),
            Text(
              'Sign in to Spotify',
              style: TextStyle(
                color: theme.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => _tryCaptureSpDc(showFeedback: true),
            child: const Text(
              'Done',
              style: TextStyle(color: _spotifyGreen, fontWeight: FontWeight.w800),
            ),
          ),
          IconButton(
            tooltip: 'Reload',
            onPressed: () => _controller.reload(),
            icon: Icon(Icons.refresh_rounded, color: theme.textSecondary),
          ),
        ],
        bottom: _progress < 100
            ? PreferredSize(
                preferredSize: const Size.fromHeight(3),
                child: LinearProgressIndicator(
                  value: _progress / 100.0,
                  minHeight: 3,
                  backgroundColor: Colors.transparent,
                  valueColor: const AlwaysStoppedAnimation<Color>(_spotifyGreen),
                ),
              )
            : null,
      ),
      body: WebViewWidget(controller: _controller),
    );
  }
}
