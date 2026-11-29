import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../providers/music_provider.dart';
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MusicProvider>();
    final song = provider.currentSong;

    if (song == null) {
      return const Scaffold(
        backgroundColor: Color(0xFF0B0E14),
        body: Center(child: Text('No song currently loaded', style: TextStyle(color: Colors.white54))),
      );
    }

    final pos = provider.position;
    final dur = provider.duration.inSeconds > 0
        ? provider.duration
        : Duration(seconds: song.duration);

    return Scaffold(
      backgroundColor: const Color(0xFF0B0E14),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF1E1B4B).withOpacity(0.5),
              const Color(0xFF0B0E14),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // 1. Top Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 32),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Column(
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              provider.isDownloaded(song.id)
                                  ? 'PLAYING OFFLINE'
                                  : (provider.isOffline ? 'OFFLINE MODE' : 'PLAYING FROM PLAYLIST'),
                              style: TextStyle(
                                color: provider.isDownloaded(song.id)
                                    ? const Color(0xFF10B981)
                                    : (provider.isOffline ? Colors.amber : Colors.white.withOpacity(0.5)),
                                fontSize: 10,
                                letterSpacing: 1.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (provider.isDownloaded(song.id)) ...[
                              const SizedBox(width: 4),
                              const Icon(Icons.offline_pin_rounded, color: Color(0xFF10B981), size: 12),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          song.album.isNotEmpty ? song.album : 'Aura Music',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(
                            _showLyrics ? Icons.music_note_rounded : Icons.lyrics_rounded,
                            color: _showLyrics ? const Color(0xFF10B981) : Colors.white70,
                            size: 24,
                          ),
                          tooltip: _showLyrics ? 'Show Artwork' : 'Show Lyrics',
                          onPressed: () {
                            setState(() {
                              _showLyrics = !_showLyrics;
                            });
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.more_vert_rounded, color: Colors.white70, size: 24),
                          tooltip: 'Song Options',
                          onPressed: () => SongOptionsBottomSheet.show(context, song),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Offline / Playback Error Banner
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

              // 2. Middle Content: Album Artwork OR Synced Lyrics (swipe left/right to skip)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onHorizontalDragStart: (_) {
                    setState(() => _isDragging = true);
                  },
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
                            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                            child: Center(
                              child: AspectRatio(
                                aspectRatio: 1,
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.6),
                                        blurRadius: 30,
                                        offset: const Offset(0, 15),
                                      ),
                                      BoxShadow(
                                        color: const Color(0xFF10B981).withOpacity(0.15),
                                        blurRadius: 40,
                                        offset: const Offset(0, 10),
                                      ),
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(20),
                                    child: song.image.isNotEmpty
                                        ? CachedNetworkImage(
                                            imageUrl: song.image,
                                            fit: BoxFit.cover,
                                            placeholder: (_, __) => Container(
                                              color: Colors.white10,
                                              child: const Icon(Icons.music_note, color: Colors.white24, size: 64),
                                            ),
                                            errorWidget: (_, __, ___) => Container(
                                              color: Colors.white10,
                                              child: const Icon(Icons.music_note, color: Colors.white24, size: 64),
                                            ),
                                          )
                                        : Container(
                                            color: Colors.white10,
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

              // 3. Track Info (Title, Artist, Like)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 8),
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
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            song.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        provider.isLiked(song.id) ? Icons.favorite : Icons.favorite_border,
                        color: provider.isLiked(song.id) ? const Color(0xFF10B981) : Colors.white54,
                        size: 28,
                      ),
                      onPressed: () {
                        provider.toggleLike(song);
                      },
                    ),
                  ],
                ),
              ),

              // 4. Scrubber Slider & Timers
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                        activeTrackColor: const Color(0xFF10B981),
                        inactiveTrackColor: Colors.white12,
                        thumbColor: Colors.white,
                        overlayColor: const Color(0xFF10B981).withOpacity(0.2),
                      ),
                      child: Slider(
                        value: dur.inSeconds > 0
                            ? pos.inSeconds.toDouble().clamp(0.0, dur.inSeconds.toDouble())
                            : 0.0,
                        max: dur.inSeconds > 0 ? dur.inSeconds.toDouble() : 1.0,
                        onChanged: (val) {
                          provider.seek(Duration(seconds: val.toInt()));
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _formatDuration(pos),
                            style: const TextStyle(color: Colors.white38, fontSize: 12),
                          ),
                          Text(
                            _formatDuration(dur),
                            style: const TextStyle(color: Colors.white38, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // 5. Playback Controls
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.shuffle_rounded,
                        color: provider.isShuffle ? const Color(0xFF10B981) : Colors.white38,
                        size: 24,
                      ),
                      onPressed: provider.toggleShuffle,
                    ),
                    IconButton(
                      icon: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 38),
                      onPressed: provider.previous,
                    ),
                    GestureDetector(
                      onTap: provider.togglePlayPause,
                      child: Container(
                        width: 66,
                        height: 66,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF10B981).withOpacity(0.4),
                              blurRadius: 20,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Center(
                          child: provider.isLoading
                              ? const SizedBox(
                                  width: 28,
                                  height: 28,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                    color: Colors.black,
                                  ),
                                )
                              : Icon(
                                  provider.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                  color: Colors.black,
                                  size: 38,
                                ),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 38),
                      onPressed: provider.next,
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.repeat_rounded,
                        color: provider.isRepeat ? const Color(0xFF10B981) : Colors.white38,
                        size: 24,
                      ),
                      onPressed: provider.toggleRepeat,
                    ),
                  ],
                ),
              ),

              // 6. Quality Badge
              Padding(
                padding: const EdgeInsets.only(bottom: 12, top: 4),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.high_quality_rounded, color: Color(0xFF10B981), size: 16),
                      const SizedBox(width: 6),
                      Text(
                        '${provider.audioQuality} kbps • Studio Lossless Audio',
                        style: const TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
