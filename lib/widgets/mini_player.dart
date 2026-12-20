import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../providers/music_provider.dart';
import '../providers/theme_provider.dart';
import '../screens/now_playing_screen.dart';
import 'dial_progress_bar.dart';

class MiniPlayer extends StatefulWidget {
  const MiniPlayer({super.key});

  /// Returns the vertical space needed at the bottom of a scrollable view
  /// so its last items are never hidden behind the floating MiniPlayer and/or
  /// FloatingGlassNavBar.
  static double bottomClearance(
    BuildContext context, {
    bool includeNavBar = false,
    bool includeSystemPadding = false,
  }) {
    final hasSong = context.select<MusicProvider, bool>((p) => p.currentSong != null);
    final navBarHeight = includeNavBar ? 82.0 : 0.0;
    final miniPlayerHeight = hasSong ? 86.0 : 0.0;
    final systemPadding = includeSystemPadding ? MediaQuery.paddingOf(context).bottom : 0.0;
    return navBarHeight + miniPlayerHeight + systemPadding + 16.0;
  }

  @override
  State<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends State<MiniPlayer> {
  double _dragOffset = 0.0;
  bool _isDragging = false;

  void _handleHorizontalDragEnd(DragEndDetails details, MusicProvider provider) {
    final velocity = details.primaryVelocity ?? 0.0;
    if (velocity < -250 || _dragOffset <= -42) {
      provider.next();
    } else if (velocity > 250 || _dragOffset >= 42) {
      provider.previous();
    }
    setState(() {
      _isDragging = false;
      _dragOffset = 0.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MusicProvider>();
    final theme = ThemeProvider.maybeWatch(context);
    final song = provider.currentSong;

    if (song == null) return const SizedBox.shrink();

    final durSeconds = provider.duration.inSeconds > 0
        ? provider.duration.inSeconds
        : song.duration;
    final progress = durSeconds > 0
        ? (provider.position.inSeconds / durSeconds).clamp(0.0, 1.0)
        : 0.0;
    final blur = theme.effectiveBlur;

    return GestureDetector(
      onHorizontalDragStart: (_) {
        setState(() => _isDragging = true);
      },
      onHorizontalDragUpdate: (details) {
        setState(() {
          _dragOffset = (_dragOffset + details.delta.dx).clamp(-72.0, 72.0);
        });
      },
      onHorizontalDragEnd: (details) => _handleHorizontalDragEnd(details, provider),
      onHorizontalDragCancel: () {
        setState(() {
          _isDragging = false;
          _dragOffset = 0.0;
        });
      },
      onTap: () {
        Navigator.of(context).push(
          PageRouteBuilder(
            pageBuilder: (_, animation, __) => const NowPlayingScreen(),
            transitionsBuilder: (_, animation, __, child) {
              const begin = Offset(0.0, 1.0);
              const end = Offset.zero;
              const curve = Curves.easeOutCubic;
              final tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
              return SlideTransition(position: animation.drive(tween), child: child);
            },
          ),
        );
      },
      child: AnimatedContainer(
        duration: _isDragging ? Duration.zero : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(_dragOffset, 0, 0),
        margin: const EdgeInsets.fromLTRB(16, 2, 16, 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: theme.isLight ? 0.14 : 0.45),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
            BoxShadow(
              color: theme.accent.withValues(alpha: 0.12),
              blurRadius: 16,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
            child: Container(
              decoration: BoxDecoration(
                color: theme.glassFill,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: theme.borderColor,
                  width: 1,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DialProgressBar(
                    progress: progress,
                    isPlaying: provider.isPlaying,
                    style: theme.progressBarStyle,
                    activeColor: theme.accent,
                    inactiveColor: Colors.transparent,
                    interactive: false,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      children: [
                        // Album Cover
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: song.image.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: song.image,
                                  width: 44,
                                  height: 44,
                                  fit: BoxFit.cover,
                                  placeholder: (_, __) => Container(
                                    width: 44,
                                    height: 44,
                                    color: Colors.white10,
                                    child: const Icon(Icons.music_note, color: Colors.white24, size: 20),
                                  ),
                                  errorWidget: (_, __, ___) => Container(
                                    width: 44,
                                    height: 44,
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [Color(0xFF2E1065), Color(0xFF0F172A)],
                                      ),
                                    ),
                                    child: const Icon(Icons.music_note, color: Colors.white24, size: 20),
                                  ),
                                )
                              : Container(
                                  width: 44,
                                  height: 44,
                                  color: Colors.white10,
                                  child: const Icon(Icons.music_note, color: Colors.white24, size: 20),
                                ),
                        ),
                        const SizedBox(width: 12),
                        // Title and Artist
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      song.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                  ),
                                  if (provider.isDownloaded(song.id)) ...[
                                    const SizedBox(width: 6),
                                    const Icon(
                                      Icons.offline_pin_rounded,
                                      color: Color(0xFF10B981),
                                      size: 14,
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                provider.playbackError ?? song.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: provider.playbackError != null
                                      ? Colors.amberAccent
                                      : Colors.white.withValues(alpha: 0.55),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Controls
                        IconButton(
                          icon: Icon(
                            provider.isLiked(song.id) ? Icons.favorite : Icons.favorite_border,
                            color: provider.isLiked(song.id) ? const Color(0xFF10B981) : Colors.white38,
                            size: 21,
                          ),
                          onPressed: () {
                            provider.toggleLike(song);
                          },
                        ),
                        GestureDetector(
                          onTap: provider.togglePlayPause,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.1),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                            ),
                            child: Center(
                              child: provider.isLoading
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Color(0xFF10B981),
                                      ),
                                    )
                                  : Icon(
                                      provider.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                      color: Colors.white,
                                      size: 24,
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          icon: const Icon(Icons.skip_next_rounded, color: Colors.white70, size: 26),
                          onPressed: provider.next,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
