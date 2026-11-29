import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/song.dart';
import '../models/playlist.dart';
import '../models/update_info.dart';
import '../providers/music_provider.dart';
import '../widgets/import_playlist_dialog.dart';
import '../widgets/song_tile.dart';
import '../widgets/update_dialog.dart';
import '../services/update_service.dart';
import '../models/genre.dart';
import '../widgets/genre_card.dart';
import '../widgets/mini_player.dart';
import 'playlist_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  AppUpdateInfo? _availableUpdate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<MusicProvider>().refreshPlaylists();
        _checkUpdateSilently();
      }
    });
  }

  Future<void> _checkUpdateSilently() async {
    try {
      final info = await UpdateService.checkForUpdate();
      if (mounted && info.hasUpdate) {
        setState(() {
          _availableUpdate = info;
        });
      }
    } catch (_) {}
  }

  void _showQualityPicker(BuildContext context) {
    final provider = context.read<MusicProvider>();
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF161B26),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Streaming Audio Quality',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                title: const Text('320 kbps (Ultra High / CD Quality)', style: TextStyle(color: Colors.white)),
                subtitle: const Text('Ultra High-Bitrate Lossless Streaming', style: TextStyle(color: Colors.white54)),
                trailing: provider.audioQuality == '320'
                    ? const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981))
                    : null,
                onTap: () {
                  provider.setAudioQuality('320');
                  Navigator.pop(context);
                },
              ),
              ListTile(
                title: const Text('160 kbps (Standard Quality)', style: TextStyle(color: Colors.white)),
                subtitle: const Text('Balanced bandwidth and audio fidelity', style: TextStyle(color: Colors.white54)),
                trailing: provider.audioQuality == '160'
                    ? const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981))
                    : null,
                onTap: () {
                  provider.setAudioQuality('160');
                  Navigator.pop(context);
                },
              ),
              ListTile(
                title: const Text('96 kbps (Data Saver)', style: TextStyle(color: Colors.white)),
                subtitle: const Text('Fastest loading on mobile data', style: TextStyle(color: Colors.white54)),
                trailing: provider.audioQuality == '96'
                    ? const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981))
                    : null,
                onTap: () {
                  provider.setAudioQuality('96');
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }



  @override
  Widget build(BuildContext context) {
    final recent = context.select<MusicProvider, List<Song>>((p) => p.recentSongs);
    final playlists = context.select<MusicProvider, List<Playlist>>((p) => p.playlists);
    final audioQuality = context.select<MusicProvider, String>((p) => p.audioQuality);

    return Scaffold(
      backgroundColor: const Color(0xFF0B0E14),
      body: SafeArea(
        child: CustomScrollView(
          physics: const ClampingScrollPhysics(),
          slivers: [
            // Top App Bar (Overflow-proof)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                child: Row(
                  children: [
                    // Brand / Logo
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF10B981), Color(0xFF3B82F6)],
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.graphic_eq_rounded, color: Colors.black, size: 20),
                          ),
                          const SizedBox(width: 10),
                          const Flexible(
                            child: Text(
                              'Aura Music',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Action Buttons (Compact & Sleek)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Update Available Badge (Hidden by default, shown ONLY when new update is available)
                        if (_availableUpdate != null && _availableUpdate!.hasUpdate) ...[
                          InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => UpdateDialog.show(context, _availableUpdate!),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.system_update_rounded, color: Color(0xFF10B981), size: 14),
                                  const SizedBox(width: 5),
                                  Text(
                                    'v${_availableUpdate!.latestVersion} Available',
                                    style: const TextStyle(
                                      color: Color(0xFF10B981),
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        // Quality Chip
                        InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => _showQualityPicker(context),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF161B26),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.high_quality_rounded, color: Color(0xFF10B981), size: 16),
                                const SizedBox(width: 4),
                                Text(
                                  '${audioQuality}k',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Offline Mode Banner
            if (context.select<MusicProvider, bool>((p) => p.isOffline))
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.wifi_off_rounded, color: Colors.amber, size: 18),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Offline Mode • Playing downloaded songs only',
                          style: TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.read<MusicProvider>().checkConnectivity(),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text('Retry', style: TextStyle(color: Colors.white, fontSize: 12)),
                      ),
                    ],
                  ),
                ),
              ),

            // Import Quick Banner
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF065F46), Color(0xFF0F172A)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFF10B981).withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Import Any Playlist',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'YouTube, JioSaavn, Spotify & Custom Lists',
                              style: TextStyle(color: Colors.white70, fontSize: 12),
                            ),
                            const SizedBox(height: 10),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF10B981),
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                              ),
                              icon: const Icon(Icons.add_link_rounded, size: 18),
                              label: const Text('Import Now', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              onPressed: () {
                                showDialog(
                                  context: context,
                                  builder: (_) => const ImportPlaylistDialog(),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.3),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.library_music_rounded, color: Color(0xFF10B981), size: 36),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Pick by Genre & Mood Section
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.category_rounded, color: Color(0xFF10B981), size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Pick by Genre & Mood',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${MusicGenre.allGenres.length} vibes',
                      style: const TextStyle(color: Colors.white38, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 95,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: MusicGenre.allGenres.length,
                  itemBuilder: (context, index) {
                    final genre = MusicGenre.allGenres[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: GenreCard(
                        genre: genre,
                        width: 175,
                      ),
                    );
                  },
                ),
              ),
            ),

            // Featured Playlists Grid / Horizontal list
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: const Text(
                  'Featured Playlists',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 190,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: playlists.length,
                  itemBuilder: (context, index) {
                    final pl = playlists[index];
                    return GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PlaylistDetailScreen(playlist: pl),
                          ),
                        );
                      },
                      child: Container(
                        width: 140,
                        margin: const EdgeInsets.symmetric(horizontal: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: pl.cover.isNotEmpty
                                      ? CachedNetworkImage(
                                          imageUrl: pl.cover,
                                          width: 140,
                                          height: 140,
                                          fit: BoxFit.cover,
                                          placeholder: (_, __) => Container(
                                            width: 140,
                                            height: 140,
                                            color: Colors.white12,
                                            child: const Icon(Icons.music_note, color: Colors.white30),
                                          ),
                                          errorWidget: (_, __, ___) => Container(
                                            width: 140,
                                            height: 140,
                                            decoration: const BoxDecoration(
                                              gradient: LinearGradient(
                                                colors: [Color(0xFF2E1065), Color(0xFF0F172A)],
                                              ),
                                            ),
                                            child: const Icon(Icons.queue_music_rounded, color: Color(0xFF10B981), size: 48),
                                          ),
                                        )
                                      : Container(
                                          width: 140,
                                          height: 140,
                                          color: const Color(0xFF1E1B4B),
                                          child: const Icon(Icons.queue_music_rounded, color: Color(0xFF10B981), size: 48),
                                        ),
                                ),
                                Positioned(
                                  right: 8,
                                  bottom: 8,
                                  child: GestureDetector(
                                    onTap: () {
                                      if (pl.tracks.isNotEmpty) {
                                        context.read<MusicProvider>().playSong(pl.tracks.first, queue: pl.tracks, index: 0);
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(7),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF10B981),
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(alpha: 0.5),
                                            blurRadius: 8,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: const Icon(Icons.play_arrow_rounded, color: Colors.black, size: 20),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              pl.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              '${pl.tracks.length} songs',
                              style: const TextStyle(color: Colors.white38, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            // Recently Played Section
            if (recent.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                  child: const Text(
                    'Recently Played',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final song = recent[index];
                    return SongTile(
                      song: song,
                      index: index,
                      queue: recent,
                    );
                  },
                  childCount: recent.length > 8 ? 8 : recent.length,
                ),
              ),
            ],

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
