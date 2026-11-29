import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/song.dart';
import '../models/genre.dart';
import '../services/saavn_service.dart';
import '../providers/music_provider.dart';
import '../widgets/song_tile.dart';
import '../widgets/genre_card.dart';
import '../widgets/mini_player.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  List<Song> _results = [];
  bool _isLoading = false;
  String _lastQuery = '';

  final List<String> _quickTags = [
    'KR\$NA',
    'Seedhe Maut',
    'AP Dhillon',
    'Shubh',
    'DIVINE',
    'Karan Aujla',
    'Arijit Singh',
    'Talha Anjum',
    'Sidhu Moose Wala',
  ];

  Future<void> _search(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      setState(() {
        _results = [];
        _isLoading = false;
        _lastQuery = '';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _lastQuery = q;
    });

    final quality = context.read<MusicProvider>().audioQuality;
    final res = await SaavnService.search(q, quality: quality);

    if (mounted) {
      setState(() {
        _results = res;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0E14),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Text(
                'Search',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
              ),
            ),

            // Search Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: _controller,
                style: const TextStyle(color: Colors.white, fontSize: 16),
                onSubmitted: _search,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search songs, artists, albums...',
                  hintStyle: const TextStyle(color: Colors.white38),
                  prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF10B981)),
                  suffixIcon: _isLoading
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF10B981)),
                          ),
                        )
                      : _controller.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, color: Colors.white38),
                              onPressed: () {
                                _controller.clear();
                                _search('');
                              },
                            )
                          : null,
                  filled: true,
                  fillColor: const Color(0xFF161B26),
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: Colors.white.withOpacity(0.08)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: Colors.white.withOpacity(0.08)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: Color(0xFF10B981)),
                  ),
                ),
              ),
            ),

            // Quick Artists Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                children: _quickTags.map((tag) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      backgroundColor: const Color(0xFF161B26),
                      side: BorderSide(color: Colors.white.withOpacity(0.08)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      label: Text(
                        tag,
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      onPressed: () {
                        _controller.text = tag;
                        _search(tag);
                      },
                    ),
                  );
                }).toList(),
              ),
            ),

            // Results List OR Genre Explorer
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: Color(0xFF10B981)),
                    )
                  : _results.isNotEmpty
                      ? ListView.builder(
                          padding: EdgeInsets.only(
                            bottom: MiniPlayer.bottomClearance(context, includeNavBar: true),
                          ),
                          itemCount: _results.length,
                          itemBuilder: (context, index) {
                            final song = _results[index];
                            return SongTile(
                              song: song,
                              index: index,
                              queue: _results,
                            );
                          },
                        )
                      : _lastQuery.isNotEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.sentiment_dissatisfied_rounded,
                                    color: Colors.white24,
                                    size: 54,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'No results found for "$_lastQuery"',
                                    style: const TextStyle(color: Colors.white38, fontSize: 14),
                                  ),
                                ],
                              ),
                            )
                          : SingleChildScrollView(
                              padding: EdgeInsets.fromLTRB(
                                20,
                                8,
                                20,
                                MiniPlayer.bottomClearance(context, includeNavBar: true),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(Icons.category_rounded, color: Color(0xFF10B981), size: 18),
                                      SizedBox(width: 8),
                                      Text(
                                        'Explore by Genre & Mood',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  GridView.builder(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      crossAxisSpacing: 12,
                                      mainAxisSpacing: 12,
                                      childAspectRatio: 1.6,
                                    ),
                                    itemCount: MusicGenre.allGenres.length,
                                    itemBuilder: (context, index) {
                                      final genre = MusicGenre.allGenres[index];
                                      return GenreCard(genre: genre);
                                    },
                                  ),
                                ],
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }
}
