import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:share_plus/share_plus.dart';
import '../models/song.dart';
import '../providers/music_provider.dart';
import '../services/aura_link_service.dart';
import 'create_playlist_dialog.dart';

class SongOptionsBottomSheet extends StatefulWidget {
  final Song song;

  const SongOptionsBottomSheet({super.key, required this.song});

  static void show(BuildContext context, Song song) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF161B26),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SongOptionsBottomSheet(song: song),
    );
  }

  @override
  State<SongOptionsBottomSheet> createState() => _SongOptionsBottomSheetState();
}

class _SongOptionsBottomSheetState extends State<SongOptionsBottomSheet> {
  bool _isDownloading = false;

  void _showAddToPlaylistDialog(BuildContext context, MusicProvider provider) {
    Navigator.pop(context); // close bottom sheet
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF161B26),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Add to Playlist', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.add, color: Color(0xFF10B981)),
                  ),
                  title: const Text('New Playlist', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  onTap: () {
                    Navigator.pop(ctx);
                    showDialog(
                      context: context,
                      builder: (_) => CreatePlaylistDialog(initialSong: widget.song),
                    );
                  },
                ),
                const Divider(color: Colors.white12),
                if (provider.playlists.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16.0),
                    child: Text('No playlists yet', style: TextStyle(color: Colors.white54)),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: provider.playlists.length,
                      itemBuilder: (_, index) {
                        final pl = provider.playlists[index];
                        final alreadyIn = pl.tracks.any((t) => t.id == widget.song.id);
                        return ListTile(
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: pl.cover.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: pl.cover,
                                    width: 40,
                                    height: 40,
                                    fit: BoxFit.cover,
                                    errorWidget: (_, __, ___) => Container(
                                      width: 40,
                                      height: 40,
                                      color: Colors.white12,
                                      child: const Icon(Icons.music_note, color: Colors.white54, size: 20),
                                    ),
                                  )
                                : Container(
                                    width: 40,
                                    height: 40,
                                    color: Colors.white12,
                                    child: const Icon(Icons.music_note, color: Colors.white54, size: 20),
                                  ),
                          ),
                          title: Text(pl.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white)),
                          subtitle: Text('${pl.tracks.length} songs', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                          trailing: alreadyIn
                              ? const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 20)
                              : const Icon(Icons.add_circle_outline_rounded, color: Colors.white54, size: 20),
                          onTap: () async {
                            if (alreadyIn) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Already in "${pl.name}"')),
                              );
                            } else {
                              await provider.addSongToPlaylist(pl.id, widget.song);
                              if (context.mounted) {
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Added to "${pl.name}"'),
                                    backgroundColor: const Color(0xFF10B981),
                                  ),
                                );
                              }
                            }
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close', style: TextStyle(color: Colors.white54)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MusicProvider>();
    final isLiked = provider.isLiked(widget.song.id);
    final isDownloaded = provider.isDownloaded(widget.song.id);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Song Info Card
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: widget.song.image.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: widget.song.image,
                          width: 54,
                          height: 54,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) => Container(
                            width: 54,
                            height: 54,
                            color: Colors.white12,
                            child: const Icon(Icons.music_note, color: Colors.white54),
                          ),
                        )
                      : Container(
                          width: 54,
                          height: 54,
                          color: Colors.white12,
                          child: const Icon(Icons.music_note, color: Colors.white54),
                        ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.song.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),
            const Divider(color: Colors.white12),

            // 1. Add to Playlist
            ListTile(
              leading: const Icon(Icons.playlist_add_rounded, color: Colors.white),
              title: const Text('Add to Playlist', style: TextStyle(color: Colors.white)),
              onTap: () => _showAddToPlaylistDialog(context, provider),
            ),

            // 2. Offline Download
            ListTile(
              leading: _isDownloading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF10B981)),
                    )
                  : Icon(
                      isDownloaded ? Icons.offline_pin_rounded : Icons.download_rounded,
                      color: isDownloaded ? const Color(0xFF10B981) : Colors.white,
                    ),
              title: Text(
                isDownloaded ? 'Downloaded (Tap to remove)' : 'Download for Offline',
                style: TextStyle(
                  color: isDownloaded ? const Color(0xFF10B981) : Colors.white,
                ),
              ),
              subtitle: Text(
                isDownloaded ? 'Saved in device memory' : 'Listen without internet connection',
                style: const TextStyle(color: Colors.white54, fontSize: 11),
              ),
              onTap: _isDownloading
                  ? null
                  : () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final nav = Navigator.of(context);
                      if (isDownloaded) {
                        await provider.deleteDownloadedSong(widget.song);
                        if (!mounted) return;
                        nav.pop();
                        messenger.showSnackBar(
                          const SnackBar(content: Text('Offline download removed')),
                        );
                      } else {
                        setState(() => _isDownloading = true);
                        final success = await provider.downloadSong(widget.song);
                        if (!mounted) return;
                        setState(() => _isDownloading = false);
                        nav.pop();
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(success ? 'Song downloaded for offline playback!' : 'Download failed'),
                            backgroundColor: success ? const Color(0xFF10B981) : Colors.redAccent,
                          ),
                        );
                      }
                    },
            ),

            // 3. Like / Favorite
            ListTile(
              leading: Icon(
                isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: isLiked ? Colors.redAccent : Colors.white,
              ),
              title: Text(
                isLiked ? 'Remove from Liked Songs' : 'Save to Liked Songs',
                style: const TextStyle(color: Colors.white),
              ),
              onTap: () {
                provider.toggleLike(widget.song);
                Navigator.pop(context);
              },
            ),

            // 3.5. Pin to Speed Dial
            ListTile(
              leading: Icon(
                provider.isPinned('song:${widget.song.id}')
                    ? Icons.push_pin_rounded
                    : Icons.push_pin_outlined,
                color: provider.isPinned('song:${widget.song.id}')
                    ? const Color(0xFF10B981)
                    : Colors.white,
              ),
              title: Text(
                provider.isPinned('song:${widget.song.id}')
                    ? 'Unpin from Speed Dial'
                    : 'Pin to Speed Dial',
                style: const TextStyle(color: Colors.white),
              ),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                final wasPinned = provider.isPinned('song:${widget.song.id}');
                await provider.togglePinSong(widget.song);
                if (!context.mounted) return;
                Navigator.pop(context);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      wasPinned
                          ? 'Removed from Speed Dial'
                          : 'Pinned "${widget.song.title}" to Speed Dial',
                    ),
                  ),
                );
              },
            ),

            // 4. Share Song
            ListTile(
              leading: const Icon(Icons.share_rounded, color: Colors.white),
              title: const Text('Share Song', style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                Share.share(
                  AuraLinkService.formatSongShareText(widget.song),
                  subject: widget.song.title,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
