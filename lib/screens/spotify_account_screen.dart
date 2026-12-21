import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/music_provider.dart';
import '../providers/spotify_account_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/import_playlist_dialog.dart';
import 'spotify_webview_login_screen.dart';

class SpotifyAccountScreen extends StatefulWidget {
  const SpotifyAccountScreen({super.key});

  @override
  State<SpotifyAccountScreen> createState() => _SpotifyAccountScreenState();
}

class _SpotifyAccountScreenState extends State<SpotifyAccountScreen> {
  static const Color _spotifyGreen = Color(0xFF1DB954);
  final TextEditingController _spDcCtrl = TextEditingController();
  bool _obscure = true;

  bool get _supportsInAppWebView => !kIsWeb && Platform.isAndroid;

  @override
  void dispose() {
    _spDcCtrl.dispose();
    super.dispose();
  }

  Future<void> _openInAppLogin() async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const SpotifyWebViewLoginScreen(),
      ),
    );
    if (ok == true && mounted) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Signed in to Spotify!')),
      );
    }
  }

  Future<void> _openSpotifyWeb() async {
    final uri = Uri.parse('https://open.spotify.com');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _syncPlaylists(SpotifyAccountProvider sp, MusicProvider music) async {
    final messenger = ScaffoldMessenger.of(context);
    final playlists = await sp.syncPlaylists();
    if (playlists.isNotEmpty) {
      await music.mergeSpotifyLibrary(spotifyPlaylists: playlists);
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Synced ${playlists.length} playlists into Library & Mixes Dial')),
        );
      }
    } else if (mounted && sp.errorMessage == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No Spotify playlists found.')),
      );
    }
  }

  Future<void> _syncLiked(SpotifyAccountProvider sp, MusicProvider music) async {
    final messenger = ScaffoldMessenger.of(context);
    final songs = await sp.syncLikedSongs();
    if (songs.isNotEmpty) {
      await music.mergeSpotifyLibrary(spotifyLikedSongs: songs);
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Synced ${songs.length} Liked Songs from Spotify')),
        );
      }
    } else if (mounted && sp.errorMessage == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No saved Spotify tracks found.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeProvider.maybeWatch(context);
    final sp = context.watch<SpotifyAccountProvider>();
    final music = context.read<MusicProvider>();

    return Scaffold(
      backgroundColor: theme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: theme.textPrimary),
        title: Row(
          children: [
            const Icon(Icons.music_note_rounded, color: _spotifyGreen, size: 22),
            const SizedBox(width: 8),
            Text(
              'Spotify Login',
              style: TextStyle(
                color: theme.textPrimary,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
        children: [
          if (sp.errorMessage != null)
            _banner(Colors.redAccent, Icons.error_outline_rounded, sp.errorMessage!),
          if (sp.statusMessage != null && sp.errorMessage == null)
            _banner(_spotifyGreen, Icons.check_circle_outline_rounded, sp.statusMessage!),

          if (!sp.isSignedIn)
            _buildSignInView(context, theme, sp)
          else ...[
            _buildProfileCard(theme, sp),
            const SizedBox(height: 18),
            _buildSyncCard(theme, sp, music),
            const SizedBox(height: 18),
            _buildImportLinkCard(context, theme),
          ],
        ],
      ),
    );
  }

  Widget _banner(Color color, IconData icon, String text) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignInView(
    BuildContext context,
    ThemeProvider theme,
    SpotifyAccountProvider sp,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Primary Login Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                _spotifyGreen.withValues(alpha: 0.24),
                theme.surfaceColor,
              ],
            ),
            border: Border.all(color: _spotifyGreen.withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _spotifyGreen,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.login_rounded, color: Colors.black, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Sign in to Spotify',
                      style: TextStyle(
                        color: theme.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Log in directly inside Aura Music to sync your Spotify playlists and Liked Songs into your Library & Mixes Dial — just like Dial.',
                style: TextStyle(color: theme.textSecondary, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 18),
              if (_supportsInAppWebView)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: sp.isBusy ? null : _openInAppLogin,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _spotifyGreen,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    icon: const Icon(Icons.open_in_browser_rounded),
                    label: const Text(
                      'Log in with Spotify',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                  ),
                )
              else
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _openSpotifyWeb,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _spotifyGreen,
                      side: BorderSide(color: _spotifyGreen.withValues(alpha: 0.5)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text(
                      'Open open.spotify.com',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Manual sp_dc Cookie Fallback (collapsible on Android, open on Desktop)
        Container(
          decoration: BoxDecoration(
            color: theme.surfaceColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: theme.borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              initiallyExpanded: !_supportsInAppWebView,
              iconColor: theme.textSecondary,
              collapsedIconColor: theme.textMuted,
              title: Text(
                'Advanced: Paste sp_dc cookie manually',
                style: TextStyle(
                  color: theme.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                'Use this if you prefer signing in from a desktop browser',
                style: TextStyle(color: theme.textMuted, fontSize: 11.5),
              ),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                _stepRow('1', 'Open open.spotify.com and sign in.', theme),
                _stepRow('2', 'Open DevTools → Application → Cookies → open.spotify.com.', theme),
                _stepRow('3', 'Copy the value of sp_dc and paste it below.', theme),
                const SizedBox(height: 10),
                TextField(
                  controller: _spDcCtrl,
                  obscureText: _obscure,
                  style: TextStyle(color: theme.textPrimary, fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: 'AQD... or sp_dc=AQD...',
                    hintStyle: TextStyle(color: theme.textMuted),
                    filled: true,
                    fillColor: theme.surfaceElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                        color: theme.textMuted,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: sp.isBusy
                        ? null
                        : () async {
                            final ok = await sp.signInWithSpDc(_spDcCtrl.text);
                            if (ok && mounted) {
                              _spDcCtrl.clear();
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _spotifyGreen,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: sp.isBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                          )
                        : const Icon(Icons.check_rounded),
                    label: const Text(
                      'Sign In with Cookie',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _stepRow(String num, String text, ThemeProvider theme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _spotifyGreen.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Text(
              num,
              style: const TextStyle(
                color: _spotifyGreen,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: theme.textSecondary, fontSize: 12.5, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileCard(ThemeProvider theme, SpotifyAccountProvider sp) {
    final profile = sp.profile;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.surfaceColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _spotifyGreen.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: _spotifyGreen.withValues(alpha: 0.2),
            backgroundImage: (profile?.imageUrl.isNotEmpty ?? false)
                ? CachedNetworkImageProvider(profile!.imageUrl)
                : null,
            child: (profile?.imageUrl.isEmpty ?? true)
                ? const Icon(Icons.person_rounded, color: _spotifyGreen, size: 28)
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile?.displayName ?? 'Spotify Signed In',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: theme.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: _spotifyGreen.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    (profile?.isPremium ?? false) ? 'PREMIUM SESSION' : 'CONNECTED',
                    style: const TextStyle(
                      color: _spotifyGreen,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: sp.signOut,
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text('Sign Out', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildSyncCard(
    ThemeProvider theme,
    SpotifyAccountProvider sp,
    MusicProvider music,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'SYNC TO AURA LIBRARY & MIXES DIAL',
            style: TextStyle(
              color: theme.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tracks play inside Aura Music using automatic audio matching — just like Dial.',
            style: TextStyle(color: theme.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: sp.isSyncing ? null : () => _syncPlaylists(sp, music),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _spotifyGreen,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: sp.isSyncing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                        )
                      : const Icon(Icons.queue_music_rounded, size: 18),
                  label: const Text('Playlists', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: sp.isSyncing ? null : () => _syncLiked(sp, music),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.textPrimary,
                    side: BorderSide(color: theme.borderColor),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.favorite_rounded, color: _spotifyGreen, size: 18),
                  label: const Text('Liked Songs', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildImportLinkCard(BuildContext context, ThemeProvider theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.borderColor),
      ),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: theme.accent.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(Icons.link_rounded, color: theme.accent, size: 20),
        ),
        title: Text(
          'Import Public Playlist URL',
          style: TextStyle(
            color: theme.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
        subtitle: Text(
          'Paste any Spotify playlist or album link',
          style: TextStyle(color: theme.textMuted, fontSize: 12),
        ),
        trailing: Icon(Icons.chevron_right_rounded, color: theme.textMuted),
        onTap: () => showDialog(
          context: context,
          builder: (_) => const ImportPlaylistDialog(),
        ),
      ),
    );
  }
}
