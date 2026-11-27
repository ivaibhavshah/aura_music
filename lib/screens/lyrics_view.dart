import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import '../providers/music_provider.dart';
import '../services/lyrics_translation_service.dart';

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

  void _showLanguagePicker(BuildContext context, MusicProvider provider) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF161B26),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.translate_rounded, color: Color(0xFF10B981), size: 20),
                      ),
                      const SizedBox(width: 12),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Lyrics Script & Language',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Transliterate or translate lines in sync',
                            style: TextStyle(color: Colors.white38, fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Divider(color: Colors.white10, height: 20),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: LyricsTranslationService.supportedLanguages.entries.map((entry) {
                      final isSelected = provider.lyricsLanguage == entry.key;
                      return ListTile(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        tileColor: isSelected ? const Color(0xFF10B981).withValues(alpha: 0.12) : null,
                        leading: Icon(
                          isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                          color: isSelected ? const Color(0xFF10B981) : Colors.white30,
                          size: 20,
                        ),
                        title: Text(
                          entry.value,
                          style: TextStyle(
                            color: isSelected ? Colors.white : Colors.white70,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            fontSize: 15,
                          ),
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          provider.setLyricsLanguage(entry.key);
                        },
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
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
      final linesToDisplay = provider.displayLyricLines.isNotEmpty
          ? provider.displayLyricLines
          : lyrics.syncedLines;

      int activeIndex = -1;

      for (int i = 0; i < linesToDisplay.length; i++) {
        if (currentPos >= linesToDisplay[i].time) {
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

      final currentLangLabel = LyricsTranslationService.supportedLanguages[provider.lyricsLanguage] ?? 'Language';

      return Stack(
        children: [
          // Background Synced Lyrics List with edge fade
          Positioned.fill(
            child: ShaderMask(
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
                  physics: const ClampingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 120),
                  itemCount: linesToDisplay.length,
                  itemBuilder: (context, index) {
                    final line = linesToDisplay[index];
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
            ),
          ),

          // Floating Glass Language Selector Chip
          Positioned(
            top: 14,
            right: 18,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _showLanguagePicker(context, provider),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF161B26).withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: provider.lyricsLanguage != 'original'
                          ? const Color(0xFF10B981).withValues(alpha: 0.6)
                          : Colors.white.withValues(alpha: 0.12),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.4),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (provider.isTranslatingLyrics) ...[
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF10B981),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ] else ...[
                        Icon(
                          Icons.translate_rounded,
                          color: provider.lyricsLanguage != 'original'
                              ? const Color(0xFF10B981)
                              : Colors.white70,
                          size: 15,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        provider.isTranslatingLyrics
                            ? 'Translating...'
                            : (provider.lyricsLanguage == 'original'
                                ? 'Language'
                                : currentLangLabel.split('(')[0].trim()),
                        style: TextStyle(
                          color: provider.lyricsLanguage != 'original'
                              ? const Color(0xFF10B981)
                              : Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 3),
                      const Icon(Icons.arrow_drop_down_rounded, color: Colors.white38, size: 18),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    // 2. Plain Lyrics Fallback
    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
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
