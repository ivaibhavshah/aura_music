import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/genre.dart';
import '../models/song.dart';
import '../services/saavn_service.dart';
import '../providers/music_provider.dart';
import '../widgets/song_tile.dart';
import '../widgets/mini_player.dart';

class GenreDetailScreen extends StatefulWidget {
  final MusicGenre genre;

  const GenreDetailScreen({super.key, required this.genre});

  @override
  State<GenreDetailScreen> createState() => _GenreDetailScreenState();
}

class _GenreDetailScreenState extends State<GenreDetailScreen> {
  List<Song> _songs = [];
  bool _isLoading = true;
  String _selectedSubcategory = 'All';

  @override
  void initState() {
    super.initState();
    _fetchGenreSongs(widget.genre.searchQuery);
  }

  Future<void> _fetchGenreSongs(String query) async {
    setState(() => _isLoading = true);
    final quality = context.read<MusicProvider>().audioQuality;
    final results = await SaavnService.search(query, quality: quality);

    if (mounted) {
      setState(() {
        _songs = results;
        _isLoading = false;
      });
    }
  }

  void _onSubcategorySelected(String sub) {
    if (sub == _selectedSubcategory) return;
    setState(() {
      _selectedSubcategory = sub;
    });

    final q = sub == 'All' ? widget.genre.searchQuery : sub;
    _fetchGenreSongs(q);
  }

  void _surprisePickSong() {
    if (_songs.isEmpty) return;
    final random = Random();
    final pickedIndex = random.nextInt(_songs.length);
    final song = _songs[pickedIndex];

    final provider = context.read<MusicProvider>();
    provider.playSong(song, queue: _songs, index: pickedIndex);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF161B26),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Row(
          children: [
            const Icon(Icons.casino_rounded, color: Color(0xFF10B981), size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '🎲 Song Picked for You!',
                    style: TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  Text(
                    '${song.title} • ${song.artist}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0E14),
      body: CustomScrollView(
        slivers: [
          // Dynamic Header
          SliverAppBar(
            expandedHeight: 220,
            pinned: true,
            backgroundColor: const Color(0xFF0B0E14),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: widget.genre.gradient,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(24, 70, 24, 20),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.black26,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(widget.genre.icon, color: Colors.white, size: 28),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.genre.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                widget.genre.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white70, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Interactive Action Bar (Surprise Me + Play Radio)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                children: [
                  // Surprise Me Button
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                        elevation: 4,
                      ),
                      icon: const Icon(Icons.casino_rounded, size: 22),
                      label: const Text(
                        'Pick Random Track',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      onPressed: _songs.isEmpty ? null : _surprisePickSong,
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Play All Button
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF161B26),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                      ),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, color: Color(0xFF10B981), size: 22),
                    label: const Text(
                      'Play Radio',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    onPressed: _songs.isEmpty
                        ? null
                        : () {
                            context.read<MusicProvider>().playSong(_songs.first, queue: _songs, index: 0);
                          },
                  ),
                ],
              ),
            ),
          ),

          // Subcategory Mood Filters
          if (widget.genre.subcategories.isNotEmpty)
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Row(
                  children: widget.genre.subcategories.map((sub) {
                    final isSelected = sub == _selectedSubcategory;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        selected: isSelected,
                        label: Text(sub),
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.black : Colors.white70,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                          fontSize: 12,
                        ),
                        backgroundColor: const Color(0xFF161B26),
                        selectedColor: const Color(0xFF10B981),
                        checkmarkColor: Colors.black,
                        side: BorderSide(
                          color: isSelected
                              ? const Color(0xFF10B981)
                              : Colors.white.withValues(alpha: 0.08),
                        ),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        onSelected: (_) => _onSubcategorySelected(sub),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

          // Track List Header
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Recommended Hits',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (!_isLoading)
                    Text(
                      '${_songs.length} songs',
                      style: const TextStyle(color: Colors.white38, fontSize: 12),
                    ),
                ],
              ),
            ),
          ),

          // Content List
          if (_isLoading)
            const SliverFillRemaining(
              child: Center(
                child: CircularProgressIndicator(color: Color(0xFF10B981)),
              ),
            )
          else if (_songs.isEmpty)
            const SliverFillRemaining(
              child: Center(
                child: Text('No tracks found for this mood.', style: TextStyle(color: Colors.white38)),
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final song = _songs[index];
                  return SongTile(
                    song: song,
                    index: index,
                    queue: _songs,
                  );
                },
                childCount: _songs.length,
              ),
            ),

          SliverToBoxAdapter(
            child: SizedBox(
              height: MiniPlayer.bottomClearance(context, includeSystemPadding: true),
            ),
          ),
        ],
      ),
      bottomSheet: SafeArea(
        top: false,
        child: Container(
          color: Colors.transparent,
          child: const MiniPlayer(),
        ),
      ),
    );
  }
}
