import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import '../providers/music_provider.dart';

class LyricsView extends StatefulWidget {
  const LyricsView({super.key});

  @override
  State<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends State<LyricsView> {
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _lineKeys = {};
  int _lastActiveIndex = -1;
  bool _userIsScrolling = false;
  Timer? _userScrollTimer;

  @override
  void dispose() {
    _userScrollTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _onUserScroll() {
    _userIsScrolling = true;
    _userScrollTimer?.cancel();
    _userScrollTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _userIsScrolling = false;
        });
      }
    });
  }

  void _smoothScrollTo(int index) {
    if (_userIsScrolling) return;
    if (index == _lastActiveIndex) return;
    _lastActiveIndex = index;

    final key = _lineKeys[index];
    if (key == null || key.currentContext == null) return;

    Scrollable.ensureVisible(
      key.currentContext!,
      alignment: 0.38,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MusicProvider>();
    final lyrics = provider.currentLyrics;

    if (provider.isLoadingLyrics) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 36,
              height: 36,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Color(0xFF10B981),
              ),
            ),
            SizedBox(height: 18),
            Text(
              'Loading synced lyrics...',
              style: TextStyle(
                color: Colors.white60,
                fontSize: 14,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      );
    }

    if (lyrics == null ||
        (!lyrics.hasSynced && (lyrics.plainLyrics == null || lyrics.plainLyrics!.isEmpty))) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.music_off_rounded, color: Colors.white38, size: 40),
            ),
            const SizedBox(height: 16),
            Text(
              'No lyrics available for "${provider.currentSong?.title ?? 'this track'}"',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    // 1. Synced Lyrics
    if (lyrics.hasSynced) {
      final currentPos = provider.position;
      int activeIndex = -1;

      for (int i = 0; i < lyrics.syncedLines.length; i++) {
        if (currentPos >= lyrics.syncedLines[i].time) {
          activeIndex = i;
        } else {
          break;
        }
      }

      if (activeIndex >= 0 && activeIndex != _lastActiveIndex) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _smoothScrollTo(activeIndex);
        });
      }

      return ShaderMask(
        shaderCallback: (bounds) {
          return const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              Colors.black,
              Colors.black,
              Colors.transparent,
            ],
            stops: [0.0, 0.12, 0.85, 1.0],
          ).createShader(bounds);
        },
        blendMode: BlendMode.dstIn,
        child: NotificationListener<UserScrollNotification>(
          onNotification: (notification) {
            if (notification.direction != ScrollDirection.idle) {
              _onUserScroll();
            }
            return false;
          },
          child: ListView.builder(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 120),
            itemCount: lyrics.syncedLines.length,
            itemBuilder: (context, index) {
              final line = lyrics.syncedLines[index];
              final isActive = index == activeIndex;
              final distance = (index - activeIndex).abs();

              final key = _lineKeys.putIfAbsent(index, () => GlobalKey());

              // Smooth cascading visual hierarchy
              double targetOpacity = 0.28;
              double targetSize = 19.0;
              FontWeight targetWeight = FontWeight.w500;

              if (isActive) {
                targetOpacity = 1.0;
                targetSize = 25.0;
                targetWeight = FontWeight.w800;
              } else if (distance == 1) {
                targetOpacity = 0.55;
                targetSize = 20.5;
                targetWeight = FontWeight.w600;
              } else if (distance == 2) {
                targetOpacity = 0.38;
                targetSize = 19.5;
                targetWeight = FontWeight.w500;
              }

              return KeyedSubtree(
                key: key,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    provider.seek(line.time);
                    _userIsScrolling = false;
                    _lastActiveIndex = -1;
                    _smoothScrollTo(index);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                    padding: EdgeInsets.symmetric(
                      vertical: isActive ? 16 : 10,
                      horizontal: 4,
                    ),
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeOutCubic,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: Colors.white.withValues(alpha: targetOpacity),
                        fontSize: targetSize,
                        fontWeight: targetWeight,
                        height: 1.35,
                        letterSpacing: isActive ? -0.3 : 0.0,
                        shadows: isActive
                            ? [
                                BoxShadow(
                                  color: const Color(0xFF10B981).withValues(alpha: 0.35),
                                  blurRadius: 20,
                                  spreadRadius: 2,
                                ),
                              ]
                            : null,
                      ),
                      child: Text(
                        line.text.isEmpty ? '♪ ♪ ♪' : line.text,
                        textAlign: TextAlign.left,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
    }

    // 2. Plain Lyrics Fallback
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 60),
      child: SelectableText(
        lyrics.plainLyrics ?? '',
        style: const TextStyle(
          color: Colors.white70,
          fontSize: 18,
          height: 1.6,
          fontWeight: FontWeight.w400,
        ),
      ),
    );
  }
}
