import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/song.dart';
import '../providers/music_provider.dart';
import 'song_options_bottom_sheet.dart';

class SongTile extends StatelessWidget {
  final Song song;
  final int? index;
  final List<Song>? queue;
  final VoidCallback? onTap;

  const SongTile({
    super.key,
    required this.song,
    this.index,
    this.queue,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isCurrent = context.select<MusicProvider, bool>((p) =>
        p.currentSong?.title == song.title && p.currentSong?.artist == song.artist);
    final isPlaying = context.select<MusicProvider, bool>((p) =>
        p.isPlaying && p.currentSong?.title == song.title && p.currentSong?.artist == song.artist);
    final isLiked = context.select<MusicProvider, bool>((p) => p.isLiked(song.id));
    final isDownloaded = context.select<MusicProvider, bool>((p) => p.isDownloaded(song.id));

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      onTap: onTap ??
          () {
            context.read<MusicProvider>().playSong(song, queue: queue, index: index);
          },
      leading: SizedBox(
        width: 50,
        height: 50,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: song.image.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: song.image,
                      width: 50,
                      height: 50,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(
                        color: Colors.white10,
                        child: const Icon(Icons.music_note, color: Colors.white24),
                      ),
                      errorWidget: (_, __, ___) => Container(
                        color: Colors.white10,
                        child: const Icon(Icons.music_note, color: Colors.white24),
                      ),
                    )
                  : Container(
                      color: Colors.white10,
                      child: const Icon(Icons.music_note, color: Colors.white24),
                    ),
            ),
            if (isCurrent)
              Container(
                decoration: BoxDecoration(
                  color: Colors.black45,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Icon(
                    isPlaying ? Icons.equalizer_rounded : Icons.play_arrow_rounded,
                    color: const Color(0xFF10B981),
                    size: 26,
                  ),
                ),
              ),
          ],
        ),
      ),
      title: Text(
        song.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: isCurrent ? const Color(0xFF10B981) : Colors.white,
          fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
          fontSize: 15,
        ),
      ),
      subtitle: Text(
        song.artist,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Colors.white54,
          fontSize: 13,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isDownloaded) ...[
            const Icon(Icons.offline_pin_rounded, color: Color(0xFF10B981), size: 16),
            const SizedBox(width: 6),
          ],
          if (song.duration > 0)
            Text(
              song.formattedDuration,
              style: const TextStyle(color: Colors.white38, fontSize: 12),
            ),
          const SizedBox(width: 4),
          IconButton(
            icon: Icon(
              isLiked ? Icons.favorite : Icons.favorite_border,
              color: isLiked ? const Color(0xFF10B981) : Colors.white38,
              size: 20,
            ),
            onPressed: () {
              context.read<MusicProvider>().toggleLike(song);
            },
          ),
          IconButton(
            icon: const Icon(Icons.more_vert_rounded, color: Colors.white54, size: 20),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () => SongOptionsBottomSheet.show(context, song),
          ),
        ],
      ),
    );
  }
}
