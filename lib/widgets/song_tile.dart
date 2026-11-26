import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/song.dart';
import '../providers/music_provider.dart';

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
    final provider = context.watch<MusicProvider>();
    final isCurrent = provider.currentSong?.title == song.title &&
        provider.currentSong?.artist == song.artist;
    final isPlaying = isCurrent && provider.isPlaying;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      onTap: onTap ??
          () {
            provider.playSong(song, queue: queue, index: index);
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
          if (song.duration > 0)
            Text(
              song.formattedDuration,
              style: const TextStyle(color: Colors.white38, fontSize: 12),
            ),
          const SizedBox(width: 8),
          IconButton(
            icon: Icon(
              provider.isLiked(song.id) ? Icons.favorite : Icons.favorite_border,
              color: provider.isLiked(song.id) ? const Color(0xFF10B981) : Colors.white38,
              size: 20,
            ),
            onPressed: () {
              provider.toggleLike(song);
            },
          ),
        ],
      ),
    );
  }
}
