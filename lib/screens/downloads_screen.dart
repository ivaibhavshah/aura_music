import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/music_provider.dart';
import '../widgets/song_tile.dart';
import '../widgets/mini_player.dart';

class DownloadsScreen extends StatelessWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MusicProvider>();
    final downloaded = provider.downloadedSongs;

    return Scaffold(
      backgroundColor: const Color(0xFF0B0E14),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Downloaded Songs',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${downloaded.length} songs saved offline',
                          style: const TextStyle(color: Colors.white54, fontSize: 13),
                        ),
                      ],
                    ),
                    if (provider.isOffline)
                      TextButton.icon(
                        onPressed: () => provider.checkConnectivity(),
                        icon: const Icon(Icons.refresh_rounded, color: Colors.amber, size: 18),
                        label: const Text('Retry', style: TextStyle(color: Colors.amber)),
                      ),
                  ],
                ),
              ),
            ),

            if (downloaded.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 24),
                    label: const Text(
                      'Play All Offline',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    onPressed: () {
                      provider.playSong(downloaded.first, queue: downloaded, index: 0, autoRecommend: false);
                    },
                  ),
                ),
              ),

            if (downloaded.isEmpty)
              const SliverFillRemaining(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.offline_pin_outlined, color: Colors.white24, size: 56),
                      SizedBox(height: 12),
                      Text(
                        'No downloaded songs yet',
                        style: TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Tap ⋮ on any song to download for offline playback',
                        style: TextStyle(color: Colors.white38, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    return SongTile(
                      song: downloaded[index],
                      queue: downloaded,
                      index: index,
                    );
                  },
                  childCount: downloaded.length,
                ),
              ),

            SliverToBoxAdapter(
              child: SizedBox(
                height: MiniPlayer.bottomClearance(context, includeNavBar: true),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
