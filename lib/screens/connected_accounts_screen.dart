import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../providers/connected_accounts_provider.dart';
import '../providers/music_provider.dart';
import '../providers/spotify_account_provider.dart';
import '../providers/theme_provider.dart';
import '../services/saavn_session_service.dart';
import '../services/ytmusic_session_service.dart';
import 'service_webview_login_screen.dart';
import 'spotify_account_screen.dart';

class ConnectedAccountsScreen extends StatefulWidget {
  const ConnectedAccountsScreen({super.key});

  @override
  State<ConnectedAccountsScreen> createState() => _ConnectedAccountsScreenState();
}

class _ConnectedAccountsScreenState extends State<ConnectedAccountsScreen> {
  static const Color _spotifyGreen = Color(0xFF1DB954);
  static const Color _saavnTeal = Color(0xFF2BC5B4);
  static const Color _ytmRed = Color(0xFFFF3D57);

  final TextEditingController _saavnCookieCtrl = TextEditingController();
  final TextEditingController _ytmCookieCtrl = TextEditingController();

  bool get _supportsWebView => !kIsWeb && Platform.isAndroid;

  @override
  void dispose() {
    _saavnCookieCtrl.dispose();
    _ytmCookieCtrl.dispose();
    super.dispose();
  }

  Future<void> _loginSaavn(ConnectedAccountsProvider accounts) async {
    final messenger = ScaffoldMessenger.of(context);
    final rawCookies = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => ServiceWebViewLoginScreen(
          title: 'Sign in to JioSaavn',
          accentColor: _saavnTeal,
          icon: Icons.headphones_rounded,
          loginUrl: 'https://www.jiosaavn.com/login',
          cookieDomainUrl: 'https://www.jiosaavn.com',
          watchDomains: const ['jiosaavn.com'],
          cookieValidator: SaavnSessionService.hasSessionCookie,
        ),
      ),
    );
    if (rawCookies != null && mounted) {
      final ok = await accounts.signInSaavn(rawCookies);
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Signed in to JioSaavn!'
                  : (accounts.saavnError ?? 'Could not sign in to JioSaavn.'),
            ),
          ),
        );
      }
    }
  }

  Future<void> _loginYtMusic(ConnectedAccountsProvider accounts) async {
    final messenger = ScaffoldMessenger.of(context);
    final rawCookies = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => ServiceWebViewLoginScreen(
          title: 'Sign in to YouTube Music',
          accentColor: _ytmRed,
          icon: Icons.play_circle_fill_rounded,
          loginUrl:
              'https://accounts.google.com/ServiceLogin?continue=https%3A%2F%2Fmusic.youtube.com%2F',
          cookieDomainUrl: 'https://music.youtube.com',
          watchDomains: const ['music.youtube.com'],
          cookieValidator: YtMusicSessionService.hasSessionCookie,
        ),
      ),
    );
    if (rawCookies != null && mounted) {
      final ok = await accounts.signInYtMusic(rawCookies);
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Signed in to YouTube Music!'
                  : (accounts.ytmError ?? 'Could not sign in to YouTube Music.'),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeProvider.maybeWatch(context);
    final spotify = context.watch<SpotifyAccountProvider>();
    final accounts = context.watch<ConnectedAccountsProvider>();
    final music = context.read<MusicProvider>();

    return Scaffold(
      backgroundColor: theme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: theme.textPrimary),
        title: Text(
          'Connected Accounts',
          style: TextStyle(
            color: theme.textPrimary,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
        children: [
          Text(
            'Sign in with your accounts to sync playlists & Liked Songs straight into your Aura Library and Mixes Dial.',
            style: TextStyle(color: theme.textMuted, fontSize: 12.5, height: 1.4),
          ),
          const SizedBox(height: 16),

          // 1. Spotify Card
          _spotifyCard(context, theme, spotify),
          const SizedBox(height: 16),

          // 2. JioSaavn Card
          _serviceCard(
            theme: theme,
            name: 'JioSaavn',
            accent: _saavnTeal,
            icon: Icons.headphones_rounded,
            signedIn: accounts.isSaavnSignedIn,
            profile: accounts.saavnProfile,
            isBusy: accounts.isSaavnBusy,
            isSyncing: accounts.isSaavnSyncing,
            statusMessage: accounts.saavnMessage,
            errorMessage: accounts.saavnError,
            cookieHint: 'Paste Cookie header from jiosaavn.com (must include L/I/B/UID)',
            cookieCtrl: _saavnCookieCtrl,
            onWebViewLogin: () => _loginSaavn(accounts),
            onManualSignIn: () async {
              final ok = await accounts.signInSaavn(_saavnCookieCtrl.text);
              if (ok && mounted) _saavnCookieCtrl.clear();
            },
            onSignOut: accounts.signOutSaavn,
            onSyncPlaylists: () async {
              final messenger = ScaffoldMessenger.of(context);
              final pls = await accounts.syncSaavnPlaylists(quality: music.audioQuality);
              if (pls.isNotEmpty) {
                await music.mergeSpotifyLibrary(spotifyPlaylists: pls);
                if (mounted) {
                  messenger.showSnackBar(
                    SnackBar(content: Text('Synced ${pls.length} JioSaavn playlists')),
                  );
                }
              }
            },
            onSyncLikes: () async {
              final messenger = ScaffoldMessenger.of(context);
              final songs = await accounts.syncSaavnLikedSongs(quality: music.audioQuality);
              if (songs.isNotEmpty) {
                await music.mergeSpotifyLibrary(spotifyLikedSongs: songs);
                if (mounted) {
                  messenger.showSnackBar(
                    SnackBar(content: Text('Synced ${songs.length} JioSaavn liked songs')),
                  );
                }
              }
            },
          ),
          const SizedBox(height: 16),

          // 3. YouTube Music Card
          _serviceCard(
            theme: theme,
            name: 'YouTube Music',
            accent: _ytmRed,
            icon: Icons.play_circle_fill_rounded,
            signedIn: accounts.isYtmSignedIn,
            profile: accounts.ytmProfile,
            isBusy: accounts.isYtmBusy,
            isSyncing: accounts.isYtmSyncing,
            statusMessage: accounts.ytmMessage,
            errorMessage: accounts.ytmError,
            cookieHint: 'Paste Cookie header from music.youtube.com (must include SAPISID)',
            cookieCtrl: _ytmCookieCtrl,
            onWebViewLogin: () => _loginYtMusic(accounts),
            onManualSignIn: () async {
              final ok = await accounts.signInYtMusic(_ytmCookieCtrl.text);
              if (ok && mounted) _ytmCookieCtrl.clear();
            },
            onSignOut: accounts.signOutYtMusic,
            onSyncPlaylists: () async {
              final messenger = ScaffoldMessenger.of(context);
              final pls = await accounts.syncYtMusicPlaylists();
              if (pls.isNotEmpty) {
                await music.mergeSpotifyLibrary(spotifyPlaylists: pls);
                if (mounted) {
                  messenger.showSnackBar(
                    SnackBar(content: Text('Synced ${pls.length} YouTube Music playlists')),
                  );
                }
              }
            },
            onSyncLikes: () async {
              final messenger = ScaffoldMessenger.of(context);
              final songs = await accounts.syncYtMusicLikedSongs();
              if (songs.isNotEmpty) {
                await music.mergeSpotifyLibrary(spotifyLikedSongs: songs);
                if (mounted) {
                  messenger.showSnackBar(
                    SnackBar(content: Text('Synced ${songs.length} YouTube Music liked songs')),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _spotifyCard(
    BuildContext context,
    ThemeProvider theme,
    SpotifyAccountProvider spotify,
  ) {
    final signedIn = spotify.isSignedIn;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.surfaceColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: signedIn ? _spotifyGreen.withValues(alpha: 0.5) : theme.borderColor,
        ),
      ),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _spotifyGreen.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.music_note_rounded, color: _spotifyGreen, size: 22),
        ),
        title: Text(
          'Spotify',
          style: TextStyle(
            color: theme.textPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        subtitle: Text(
          signedIn
              ? 'Signed in as ${spotify.profile?.displayName ?? 'Spotify User'}'
              : 'Tap to log in & sync playlists/likes',
          style: TextStyle(
            color: signedIn ? _spotifyGreen : theme.textMuted,
            fontSize: 12,
          ),
        ),
        trailing: Icon(Icons.chevron_right_rounded, color: theme.textMuted),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SpotifyAccountScreen()),
        ),
      ),
    );
  }

  Widget _serviceCard({
    required ThemeProvider theme,
    required String name,
    required Color accent,
    required IconData icon,
    required bool signedIn,
    required ServiceProfile? profile,
    required bool isBusy,
    required bool isSyncing,
    required String? statusMessage,
    required String? errorMessage,
    required String cookieHint,
    required TextEditingController cookieCtrl,
    required VoidCallback onWebViewLogin,
    required VoidCallback onManualSignIn,
    required VoidCallback onSignOut,
    required VoidCallback onSyncPlaylists,
    required VoidCallback onSyncLikes,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.surfaceColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: signedIn ? accent.withValues(alpha: 0.5) : theme.borderColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: accent.withValues(alpha: 0.18),
                backgroundImage: (profile?.imageUrl.isNotEmpty ?? false)
                    ? CachedNetworkImageProvider(profile!.imageUrl)
                    : null,
                child: (profile?.imageUrl.isEmpty ?? true)
                    ? Icon(icon, color: accent, size: 22)
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        color: theme.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      signedIn
                          ? '${profile?.displayName ?? name} • ${profile?.subtitle ?? 'Connected'}'
                          : 'Not connected',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: signedIn ? accent : theme.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (signedIn)
                TextButton(
                  onPressed: onSignOut,
                  style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                  child: const Text('Sign Out', style: TextStyle(fontSize: 12)),
                ),
            ],
          ),
          if (errorMessage != null) ...[
            const SizedBox(height: 10),
            Text(errorMessage, style: const TextStyle(color: Colors.redAccent, fontSize: 11.5)),
          ] else if (statusMessage != null) ...[
            const SizedBox(height: 10),
            Text(statusMessage, style: TextStyle(color: accent, fontSize: 11.5)),
          ],
          const SizedBox(height: 14),
          if (signedIn)
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: isSyncing ? null : onSyncPlaylists,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: isSyncing
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                          )
                        : const Icon(Icons.queue_music_rounded, size: 17),
                    label: const Text('Playlists', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: isSyncing ? null : onSyncLikes,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.textPrimary,
                      side: BorderSide(color: theme.borderColor),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: Icon(Icons.favorite_rounded, color: accent, size: 17),
                    label: const Text('Liked Songs', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            )
          else ...[
            if (_supportsWebView)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: isBusy ? null : onWebViewLogin,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.login_rounded, size: 18),
                  label: Text(
                    'Log in with $name',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                initiallyExpanded: !_supportsWebView,
                iconColor: theme.textSecondary,
                collapsedIconColor: theme.textMuted,
                title: Text(
                  'Advanced: Paste cookies manually',
                  style: TextStyle(
                    color: theme.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                children: [
                  TextField(
                    controller: cookieCtrl,
                    maxLines: 2,
                    style: TextStyle(color: theme.textPrimary, fontSize: 12.5),
                    decoration: InputDecoration(
                      hintText: cookieHint,
                      hintStyle: TextStyle(color: theme.textMuted, fontSize: 11.5),
                      filled: true,
                      fillColor: theme.surfaceElevated,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: isBusy ? null : onManualSignIn,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: accent,
                        side: BorderSide(color: accent.withValues(alpha: 0.5)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text('Sign in to $name'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
