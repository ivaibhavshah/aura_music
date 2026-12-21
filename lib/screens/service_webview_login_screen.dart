import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../providers/theme_provider.dart';

/// Reusable in-app WebView login screen that captures `HttpOnly` session cookies
/// via Android's native `CookieManager` (`com.auramusic.aura_music/cookies`).
class ServiceWebViewLoginScreen extends StatefulWidget {
  final String title;
  final Color accentColor;
  final IconData icon;
  final String loginUrl;
  final String cookieDomainUrl;
  final List<String> watchDomains;
  final bool Function(String rawCookies) cookieValidator;

  const ServiceWebViewLoginScreen({
    super.key,
    required this.title,
    required this.accentColor,
    required this.icon,
    required this.loginUrl,
    required this.cookieDomainUrl,
    required this.watchDomains,
    required this.cookieValidator,
  });

  @override
  State<ServiceWebViewLoginScreen> createState() =>
      _ServiceWebViewLoginScreenState();
}

class _ServiceWebViewLoginScreenState extends State<ServiceWebViewLoginScreen> {
  static const MethodChannel _cookieChannel =
      MethodChannel('com.auramusic.aura_music/cookies');

  late final WebViewController _controller;
  int _progress = 0;
  bool _checking = false;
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
            if (widget.watchDomains.any((d) => url.contains(d))) {
              _tryCaptureCookies();
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.loginUrl));
  }

  Future<void> _tryCaptureCookies({bool showFeedback = false}) async {
    if (_checking || _completed || !mounted) return;
    _checking = true;
    try {
      final rawCookies = await _cookieChannel.invokeMethod<String>(
        'getCookies',
        {'url': widget.cookieDomainUrl},
      );
      if (rawCookies != null &&
          rawCookies.isNotEmpty &&
          widget.cookieValidator(rawCookies)) {
        if (mounted && !_completed) {
          _completed = true;
          Navigator.of(context).pop<String>(rawCookies);
          return;
        }
      }

      if (showFeedback && mounted && !_completed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Not signed in yet. Finish logging into ${widget.title} above first.',
            ),
          ),
        );
      }
    } catch (e) {
      if (showFeedback && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not read session cookies: $e')),
        );
      }
    } finally {
      _checking = false;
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
            Icon(widget.icon, color: widget.accentColor, size: 20),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: theme.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => _tryCaptureCookies(showFeedback: true),
            child: Text(
              'Done',
              style: TextStyle(
                color: widget.accentColor,
                fontWeight: FontWeight.w800,
              ),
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
                  valueColor: AlwaysStoppedAnimation<Color>(widget.accentColor),
                ),
              )
            : null,
      ),
      body: WebViewWidget(controller: _controller),
    );
  }
}
