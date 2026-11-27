import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:share_plus/share_plus.dart';
import '../models/playlist.dart';
import '../providers/music_provider.dart';
import '../widgets/song_tile.dart';
import '../widgets/mini_player.dart';

class PlaylistDetailScreen extends StatelessWidget {
  final Playlist playlist;

  const PlaylistDetailScreen({super.key, required this.playlist});

  void _confirmDelete(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF161B26),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Playlist', style: TextStyle(color: Colors.white)),
        content: Text(
          'Are you sure you want to delete "${playlist.name}"?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
            onPressed: () => Navigator.pop(ctx),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
            onPressed: () {
              context.read<MusicProvider>().deletePlaylist(playlist.id);
              Navigator.pop(ctx); // Close dialog
              Navigator.pop(context); // Go back from playlist detail
            },
          ),
        ],
      ),
    );
  }

  void _sharePlaylist(BuildContext context, Playlist pl) {
    if (pl.tracks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Playlist has no tracks to share')),
      );
      return;
    }
    final buffer = StringBuffer();
    buffer.writeln('🎵 Aura Music Playlist: ${pl.name}');
    buffer.writeln('Total Tracks: ${pl.tracks.length}\n');
    for (int i = 0; i < pl.tracks.length; i++) {
      final t = pl.tracks[i];
      buffer.writeln('${i + 1}. ${t.title} - ${t.artist}');
    }
    buffer.writeln('\nImport into Aura Music with 1 tap!');
    Share.share(buffer.toString(), subject: pl.name);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MusicProvider>();
    // Check if playlist still exists
    final currentPl = provider.playlists.firstWhere(
      (p) => p.id == playlist.id,
      orElse: () => playlist,
    );

    return Scaffold(
      backgroundColor: const Color(0xFF0B0E14),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: const Color(0xFF0B0E14),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.share_rounded, color: Colors.white),
                tooltip: 'Share Playlist',
                onPressed: () => _sharePlaylist(context, currentPl),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFF2E1065).withOpacity(0.6),
                      const Color(0xFF0B0E14),
                    ],
                  ),
                ),
                padding: const EdgeInsets.only(left: 20, right: 20, top: 60, bottom: 20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // Cover Image
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: currentPl.cover.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: currentPl.cover,
                              width: 140,
                              height: 140,
                              fit: BoxFit.cover,
                              placeholder: (_, __) => Container(
                                width: 140,
                                height: 140,
                                color: Colors.white12,
                                child: const Icon(Icons.music_note, color: Colors.white30, size: 50),
                              ),
                              errorWidget: (_, __, ___) => Container(
                                width: 140,
                                height: 140,
                                color: Colors.white12,
                                child: const Icon(Icons.music_note, color: Colors.white30, size: 50),
                              ),
                            )
                          : Container(
                              width: 140,
                              height: 140,
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E1B4B),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const Icon(Icons.queue_music_rounded, color: Color(0xFF10B981), size: 60),
                            ),
                    ),
                    const SizedBox(width: 16),
                    // Info
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withOpacity(0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              currentPl.isSpotify ? 'SPOTIFY IMPORT' : 'PLAYLIST',
                              style: const TextStyle(
                                color: Color(0xFF10B981),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            currentPl.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${currentPl.tracks.length} songs • Auto ${provider.audioQuality}kbps Stream',
                            style: const TextStyle(color: Colors.white60, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Action Buttons: Play All & Delete
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 24),
                    label: const Text('Play All', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    onPressed: currentPl.tracks.isEmpty
                        ? null
                        : () {
                            provider.playSong(
                              currentPl.tracks.first,
                              queue: currentPl.tracks,
                              index: 0,
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Playing "${currentPl.tracks.first.title}"'),
                                backgroundColor: const Color(0xFF10B981),
                                duration: const Duration(seconds: 2),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white70,
                      side: const BorderSide(color: Colors.white24, width: 1.2),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                    ),
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: const Text('Share', style: TextStyle(fontWeight: FontWeight.w600)),
                    onPressed: () => _sharePlaylist(context, currentPl),
                  ),
                  if (currentPl.id != 'liked_songs' && currentPl.id != 'downloaded_songs') ...[
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                        side: const BorderSide(color: Colors.redAccent, width: 1.2),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Delete', style: TextStyle(fontWeight: FontWeight.w600)),
                      onPressed: () => _confirmDelete(context),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Track List
          if (currentPl.tracks.isEmpty)
            const SliverFillRemaining(
              child: Center(
                child: Text('This playlist has no songs yet', style: TextStyle(color: Colors.white38)),
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final song = currentPl.tracks[index];
                  return SongTile(
                    song: song,
                    index: index,
                    queue: currentPl.tracks,
                  );
                },
                childCount: currentPl.tracks.length,
              ),
            ),

          const SliverToBoxAdapter(child: SizedBox(height: 120)),
        ],
      ),
      bottomSheet: Container(
        color: Colors.transparent,
        child: const MiniPlayer(),
      ),
    );
  }
}
