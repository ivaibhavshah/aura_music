import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../providers/music_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/audio_effects_sheet.dart';
import '../widgets/dial_progress_bar.dart';
import '../widgets/song_options_bottom_sheet.dart';
import 'lyrics_view.dart';

class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> {
  bool _showLyrics = false;
  double _dragOffset = 0.0;
  bool _isDragging = false;

  void _handleHorizontalDragEnd(DragEndDetails details, MusicProvider provider) {
    final velocity = details.primaryVelocity ?? 0.0;
    if (velocity < -250 || _dragOffset <= -50) {
      provider.next();
    } else if (velocity > 250 || _dragOffset >= 50) {
      provider.previous();
    }
    setState(() {
      _isDragging = false;
      _dragOffset = 0.0;
    });
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  bool _safeHasEffects(MusicProvider provider) {
    try {
      return provider.hasActiveEffects;
    } catch (_) {
      return false;
    }
  }

  bool _safeIsPinned(MusicProvider provider, String key) {
    try {
      return provider.isPinned(key);
    } catch (_) {
      return false;
    }
  }

  String _safeEffectsLabel(MusicProvider provider) {
    try {
      final parts = <String>[];
      if ((provider.playbackSpeed - 1.0).abs() > 0.01) {
        parts.add('${provider.playbackSpeed.toStringAsFixed(2)}×');
      }
      if (provider.is8DEnabled) {
        parts.add('8D');
      } else if (provider.spatialBalance.abs() > 0.05) {
        parts.add('PAN');
      }
      return parts.join(' • ');
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MusicProvider>();
    final theme = ThemeProvider.maybeWatch(context);
    final song = provider.currentSong;

    if (song == null) {
      return Scaffold(
        backgroundColor: theme.background,
        body: Center(
          child: Text(
            'No song currently loaded',
            style: TextStyle(color: theme.textMuted),
          ),
        ),
      );
    }

    final pos = provider.position;
    final dur = provider.duration.inSeconds > 0
        ? provider.duration
        : Duration(seconds: song.duration);
    final progress = dur.inSeconds > 0
        ? (pos.inSeconds / dur.inSeconds).clamp(0.0, 1.0)
        : 0.0;

    final playerStyle = theme.playerTheme;
    final hasEffects = _safeHasEffects(provider);
    final effectsLabel = _safeEffectsLabel(provider);
    final isPinned = _safeIsPinned(provider, 'song:${song.id}');

    final artRadius = switch (playerStyle) {
      PlayerThemeStyle.materialYou => 34.0,
      PlayerThemeStyle.ytMusic => 14.0,
      PlayerThemeStyle.appleMusic => 24.0,
    };

    return Scaffold(
      backgroundColor: theme.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Dynamic Ambient Blurred Artwork Backdrop
          if (song.image.isNotEmpty)
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 55, sigmaY: 55),
              child: Opacity(
                opacity: theme.isLight ? 0.22 : 0.36,
                child: CachedNetworkImage(
                  imageUrl: song.image,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  theme.accent.withValues(alpha: theme.isLight ? 0.14 : 0.22),
                  theme.background.withValues(alpha: theme.isLight ? 0.72 : 0.65),
                  theme.background,
                ],
                stops: const [0.0, 0.55, 1.0],
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // 1. Top Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: theme.textPrimary,
                          size: 32,
                        ),
                        onPressed: () => Navigator.pop(context),
                      ),
                      if (playerStyle == PlayerThemeStyle.ytMusic)
                        _buildSongLyricsPill(theme)
                      else
                        Column(
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  provider.isDownloaded(song.id)
                                      ? 'PLAYING OFFLINE'
                                      : (provider.isOffline ? 'OFFLINE MODE' : 'NOW PLAYING'),
                                  style: TextStyle(
                                    color: provider.isDownloaded(song.id)
                                        ? theme.accent
                                        : (provider.isOffline ? Colors.amber : theme.textMuted),
                                    fontSize: 10,
                                    letterSpacing: 1.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (provider.isDownloaded(song.id)) ...[
                                  const SizedBox(width: 4),
                                  Icon(Icons.offline_pin_rounded, color: theme.accent, size: 12),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 190),
                              child: Text(
                                song.album.isNotEmpty ? song.album : 'Aura Music',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: theme.textPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (playerStyle != PlayerThemeStyle.ytMusic)
                            IconButton(
                              icon: Icon(
                                _showLyrics ? Icons.album_rounded : Icons.lyrics_rounded,
                                color: _showLyrics ? theme.accent : theme.textSecondary,
                                size: 22,
                              ),
                              tooltip: _showLyrics ? 'Show Artwork' : 'Show Lyrics',
                              onPressed: () => setState(() => _showLyrics = !_showLyrics),
                            ),
                          IconButton(
                            icon: Icon(Icons.more_vert_rounded, color: theme.textSecondary, size: 23),
                            tooltip: 'Song Options',
                            onPressed: () => SongOptionsBottomSheet.show(context, song),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Error Banner
                if (provider.playbackError != null)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.wifi_off_rounded, color: Colors.amber, size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            provider.playbackError!,
                            style: const TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),

                // 2. Middle Content: Artwork or Synced Lyrics (swipe L/R to skip)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onHorizontalDragStart: (_) => setState(() => _isDragging = true),
                    onHorizontalDragUpdate: (details) {
                      setState(() {
                        _dragOffset = (_dragOffset + details.delta.dx).clamp(-90.0, 90.0);
                      });
                    },
                    onHorizontalDragEnd: (details) => _handleHorizontalDragEnd(details, provider),
                    onHorizontalDragCancel: () {
                      setState(() {
                        _isDragging = false;
                        _dragOffset = 0.0;
                      });
                    },
                    child: AnimatedContainer(
                      duration: _isDragging ? Duration.zero : const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      transform: Matrix4.translationValues(_dragOffset, 0, 0),
                      child: _showLyrics
                          ? const LyricsView()
                          : Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: playerStyle == PlayerThemeStyle.appleMusic ? 26 : 34,
                                vertical: 12,
                              ),
                              child: Center(
                                child: AspectRatio(
                                  aspectRatio: 1,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 260),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(artRadius),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: theme.isLight ? 0.22 : 0.6),
                                          blurRadius: 32,
                                          offset: const Offset(0, 16),
                                        ),
                                        BoxShadow(
                                          color: theme.accent.withValues(alpha: 0.22),
                                          blurRadius: 42,
                                          offset: const Offset(0, 10),
                                        ),
                                      ],
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(artRadius),
                                      child: song.image.isNotEmpty
                                          ? CachedNetworkImage(
                                              imageUrl: song.image,
                                              fit: BoxFit.cover,
                                              placeholder: (_, __) => Container(
                                                color: theme.surfaceElevated,
                                                child: const Icon(Icons.music_note, color: Colors.white24, size: 64),
                                              ),
                                              errorWidget: (_, __, ___) => Container(
                                                color: theme.surfaceElevated,
                                                child: const Icon(Icons.music_note, color: Colors.white24, size: 64),
                                              ),
                                            )
                                          : Container(
                                              color: theme.surfaceElevated,
                                              child: const Icon(Icons.music_note, color: Colors.white24, size: 64),
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ),
                ),

                // 3. Track Info + Like + Pin
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: theme.textPrimary,
                                fontSize: playerStyle == PlayerThemeStyle.materialYou ? 24 : 22,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              song.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: theme.textSecondary,
                                fontSize: 15.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: isPinned ? 'Unpin from Speed Dial' : 'Pin to Speed Dial',
                        icon: Icon(
                          isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                          color: isPinned ? theme.accent : theme.textMuted,
                          size: 22,
                        ),
                        onPressed: () {
                          try {
                            provider.togglePinSong(song);
                          } catch (_) {}
                        },
                      ),
                      IconButton(
                        icon: Icon(
                          provider.isLiked(song.id) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          color: provider.isLiked(song.id) ? theme.accent : theme.textSecondary,
                          size: 26,
                        ),
                        onPressed: () => provider.toggleLike(song),
                      ),
                    ],
                  ),
                ),

                // 4. Dial Progress Bar (Glow / Wave / Plain)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Column(
                    children: [
                      DialProgressBar(
                        progress: progress,
                        isPlaying: provider.isPlaying,
                        style: theme.progressBarStyle,
                        activeColor: theme.accent,
                        inactiveColor: theme.textMuted.withValues(alpha: 0.25),
                        thumbColor: theme.textPrimary,
                        onSeek: (ratio) {
                          final targetSec = (dur.inSeconds * ratio).round();
                          provider.seek(Duration(seconds: targetSec));
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _formatDuration(pos),
                              style: TextStyle(color: theme.textMuted, fontSize: 12),
                            ),
                            Text(
                              _formatDuration(dur),
                              style: TextStyle(color: theme.textMuted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // 5. Playback Controls (Hold Play for Audio Effects!)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                        icon: Icon(
                          Icons.shuffle_rounded,
                          color: provider.isShuffle ? theme.accent : theme.textMuted,
                          size: 24,
                        ),
                        onPressed: provider.toggleShuffle,
                      ),
                      IconButton(
                        icon: Icon(Icons.skip_previous_rounded, color: theme.textPrimary, size: 38),
                        onPressed: provider.previous,
                      ),
                      GestureDetector(
                        onTap: provider.togglePlayPause,
                        onLongPress: () => AudioEffectsSheet.show(context),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: playerStyle == PlayerThemeStyle.materialYou ? 84 : 68,
                          height: 68,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(
                              playerStyle == PlayerThemeStyle.materialYou ? 26 : 34,
                            ),
                            color: playerStyle == PlayerThemeStyle.materialYou
                                ? theme.accent
                                : theme.textPrimary,
                            boxShadow: [
                              BoxShadow(
                                color: theme.accent.withValues(alpha: 0.42),
                                blurRadius: 22,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: Center(
                            child: provider.isLoading
                                ? SizedBox(
                                    width: 28,
                                    height: 28,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 3,
                                      color: theme.isLight ? Colors.white : Colors.black,
                                    ),
                                  )
                                : Icon(
                                    provider.isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: playerStyle == PlayerThemeStyle.materialYou
                                        ? Colors.black
                                        : (theme.isLight ? Colors.white : Colors.black),
                                    size: 38,
                                  ),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.skip_next_rounded, color: theme.textPrimary, size: 38),
                        onPressed: provider.next,
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.repeat_rounded,
                          color: provider.isRepeat ? theme.accent : theme.textMuted,
                          size: 24,
                        ),
                        onPressed: provider.toggleRepeat,
                      ),
                    ],
                  ),
                ),

                // 6. Bottom Utility Bar: Quality + Audio Effects (Dial Hold-Play / FX)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 2, 24, 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _utilityPill(
                        theme: theme,
                        icon: Icons.high_quality_rounded,
                        label: '${provider.audioQuality} kbps',
                        active: false,
                        onTap: () => SongOptionsBottomSheet.show(context, song),
                      ),
                      const SizedBox(width: 10),
                      _utilityPill(
                        theme: theme,
                        icon: Icons.tune_rounded,
                        label: hasEffects && effectsLabel.isNotEmpty
                            ? 'FX • $effectsLabel'
                            : 'Audio FX',
                        active: hasEffects,
                        onTap: () => AudioEffectsSheet.show(context),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSongLyricsPill(ThemeProvider theme) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: theme.surfaceColor.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: theme.borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _pillTab('Song', !_showLyrics, theme, () => setState(() => _showLyrics = false)),
          _pillTab('Lyrics', _showLyrics, theme, () => setState(() => _showLyrics = true)),
        ],
      ),
    );
  }

  Widget _pillTab(String label, bool active, ThemeProvider theme, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
        decoration: BoxDecoration(
          color: active ? theme.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.black : theme.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _utilityPill({
    required ThemeProvider theme,
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? theme.accent.withValues(alpha: 0.18)
              : theme.surfaceColor.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active ? theme.accent : theme.borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: active ? theme.accent : theme.textSecondary, size: 15),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: active ? theme.accent : theme.textSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
