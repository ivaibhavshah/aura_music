import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/dial_item.dart';
import '../models/playlist.dart';
import '../models/song.dart';
import '../providers/music_provider.dart';
import '../providers/theme_provider.dart';
import '../screens/playlist_detail_screen.dart';
import 'song_options_bottom_sheet.dart';

class SpeedDialHub extends StatefulWidget {
  final ValueChanged<String> onArtistSelected;

  const SpeedDialHub({
    super.key,
    required this.onArtistSelected,
  });

  @override
  State<SpeedDialHub> createState() => _SpeedDialHubState();
}

class _SpeedDialHubState extends State<SpeedDialHub> {
  final PageController _pageController = PageController();
  int _activePage = 0;

  static const _pageTitles = ['Speed Dial', 'Mixes Dial', 'Artist Dial'];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _showTileMenu(BuildContext context, DialItem item, int index, int total) {
    final music = context.read<MusicProvider>();
    final theme = ThemeProvider.maybeRead(context);
    final isPinned = music.isPinned(item.key);

    showModalBottomSheet(
      context: context,
      backgroundColor: theme.surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                isPinned ? Icons.push_pin_outlined : Icons.push_pin_rounded,
                color: theme.accent,
              ),
              title: Text(
                isPinned ? 'Unpin from Speed Dial' : 'Pin to Speed Dial',
                style: TextStyle(color: theme.textPrimary, fontWeight: FontWeight.w600),
              ),
              onTap: () async {
                Navigator.pop(context);
                if (isPinned) {
                  await music.unpinDialItem(item.key);
                } else if (item.type == DialItemType.song && item.payload != null) {
                  await music.togglePinSong(Song.fromJson(item.payload!));
                }
              },
            ),
            if (isPinned && index > 0)
              ListTile(
                leading: Icon(Icons.arrow_back_rounded, color: theme.textPrimary),
                title: Text('Move Left', style: TextStyle(color: theme.textPrimary)),
                onTap: () {
                  Navigator.pop(context);
                  music.moveDialItem(index, index - 1);
                },
              ),
            if (isPinned && index < total - 1)
              ListTile(
                leading: Icon(Icons.arrow_forward_rounded, color: theme.textPrimary),
                title: Text('Move Right', style: TextStyle(color: theme.textPrimary)),
                onTap: () {
                  Navigator.pop(context);
                  music.moveDialItem(index, index + 1);
                },
              ),
            if (item.type == DialItemType.song && item.payload != null)
              ListTile(
                leading: Icon(Icons.more_horiz_rounded, color: theme.textPrimary),
                title: Text('More Song Options', style: TextStyle(color: theme.textPrimary)),
                onTap: () {
                  Navigator.pop(context);
                  SongOptionsBottomSheet.show(context, Song.fromJson(item.payload!));
                },
              ),
          ],
        ),
      ),
    );
  }

  List<DialItem> _buildSpeedDialItems(MusicProvider music) {
    final pinned = music.pinnedDials;
    if (pinned.isNotEmpty) {
      return pinned.take(9).toList();
    }

    // Smart auto-populated defaults when user hasn't pinned anything yet
    final items = <DialItem>[];
    if (music.likedSongs.isNotEmpty) {
      items.add(DialItem(
        id: 'liked_songs',
        type: DialItemType.playlist,
        title: 'Liked Songs',
        subtitle: '${music.likedSongs.length} tracks',
        image: music.likedSongs.first.image,
      ));
    }
    if (music.mostPlayedSongs.isNotEmpty) {
      items.add(DialItem(
        id: 'most_played',
        type: DialItemType.playlist,
        title: 'On Repeat',
        subtitle: '${music.mostPlayedSongs.length} tracks',
        image: music.mostPlayedSongs.first.image,
      ));
    }
    for (final s in music.recentSongs.take(3)) {
      items.add(DialItem(
        id: s.id,
        type: DialItemType.song,
        title: s.title,
        subtitle: s.artist,
        image: s.image,
        payload: s.toJson(),
      ));
    }
    for (final pl in music.playlists) {
      if (items.length >= 6) break;
      final cover = pl.cover.isNotEmpty
          ? pl.cover
          : (pl.tracks.isNotEmpty ? pl.tracks.first.image : '');
      items.add(DialItem(
        id: pl.id,
        type: DialItemType.playlist,
        title: pl.name,
        subtitle: '${pl.tracks.length} tracks',
        image: cover,
      ));
    }
    return items.take(9).toList();
  }

  void _openDialItem(BuildContext context, DialItem item, MusicProvider music) {
    if (item.type == DialItemType.song && item.payload != null) {
      music.playSong(Song.fromJson(item.payload!));
      return;
    }
    if (item.type == DialItemType.artist) {
      widget.onArtistSelected(item.title);
      return;
    }

    Playlist? target;
    if (item.id == 'liked_songs') {
      target = Playlist(
        id: 'liked_songs',
        name: 'Liked Songs',
        cover: item.image,
        tracks: music.likedSongs,
      );
    } else if (item.id == 'most_played') {
      target = Playlist(
        id: 'most_played',
        name: 'On Repeat • Most Played',
        cover: item.image,
        tracks: music.mostPlayedSongs,
      );
    } else if (item.id == 'recently_played') {
      target = Playlist(
        id: 'recently_played',
        name: 'Recently Played',
        cover: item.image,
        tracks: music.recentSongs,
      );
    } else {
      final matches = music.playlists.where((p) => p.id == item.id);
      if (matches.isNotEmpty) target = matches.first;
    }

    if (target != null) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PlaylistDetailScreen(playlist: target!)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final theme = ThemeProvider.maybeWatch(context);
    final cols = theme.dialColumns;
    final showLabels = theme.showDialLabels;

    final speedItems = _buildSpeedDialItems(music);
    final mixItems = music.playlists.take(cols * 2).toList();
    final artists = music.topArtists.take(cols * 2).toList();

    final rows = ((speedItems.length.clamp(1, cols * 3)) / cols).ceil().clamp(2, 3);
    final double tileAspect = showLabels ? 0.92 : 1.0;
    final screenW = MediaQuery.sizeOf(context).width;
    final usableW = screenW - 36 - (cols - 1) * 10;
    final tileW = usableW / cols;
    final gridHeight = rows * (tileW / tileAspect) + (rows - 1) * 10 + 8;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Dial Header + Page Switcher Pills
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: List.generate(_pageTitles.length, (i) {
                      final active = _activePage == i;
                      return GestureDetector(
                        onTap: () {
                          _pageController.animateToPage(
                            i,
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                          );
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.only(right: 14),
                          padding: const EdgeInsets.only(bottom: 4),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: active ? theme.accent : Colors.transparent,
                                width: 2.2,
                              ),
                            ),
                          ),
                          child: Text(
                            _pageTitles[i],
                            style: TextStyle(
                              color: active ? theme.textPrimary : theme.textMuted,
                              fontSize: active ? 18 : 15,
                              fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
              if (_activePage == 0 && music.pinnedDials.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: theme.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${music.pinnedDials.length} pinned',
                    style: TextStyle(
                      color: theme.accent,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),

        // Swipeable Dial Pages
        SizedBox(
          height: gridHeight.clamp(220.0, 440.0),
          child: PageView(
            controller: _pageController,
            onPageChanged: (idx) => setState(() => _activePage = idx),
            children: [
              // Page 0: Speed Dial Grid
              _buildSpeedDialPage(context, speedItems, cols, showLabels, tileAspect, music, theme),
              // Page 1: Mixes Dial Grid
              _buildMixesDialPage(context, mixItems, cols, showLabels, tileAspect, theme),
              // Page 2: Artist Dial Grid
              _buildArtistDialPage(context, artists, cols, theme),
            ],
          ),
        ),

        // Subtle Page Dots
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_pageTitles.length, (i) {
            final active = _activePage == i;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: active ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: active ? theme.accent : theme.textMuted.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(6),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildSpeedDialPage(
    BuildContext context,
    List<DialItem> items,
    int cols,
    bool showLabels,
    double aspectRatio,
    MusicProvider music,
    ThemeProvider theme,
  ) {
    if (items.isEmpty) {
      return Center(
        child: Text(
          'Long-press songs or playlists to pin them here',
          style: TextStyle(color: theme.textMuted, fontSize: 13),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: aspectRatio,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final isPinned = music.isPinned(item.key);
        return GestureDetector(
          onTap: () => _openDialItem(context, item, music),
          onLongPress: () => _showTileMenu(context, item, index, items.length),
          child: Container(
            decoration: BoxDecoration(
              color: theme.surfaceColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: theme.borderColor, width: 0.9),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: theme.isLight ? 0.08 : 0.32),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (item.image.isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: item.image,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => _tileFallback(item, theme),
                  )
                else
                  _tileFallback(item, theme),
                if (showLabels)
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.15),
                            Colors.black.withValues(alpha: 0.82),
                          ],
                          stops: const [0.35, 0.62, 1.0],
                        ),
                      ),
                    ),
                  ),
                if (isPinned)
                  Positioned(
                    top: 7,
                    right: 7,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.52),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.push_pin_rounded, color: theme.accent, size: 12),
                    ),
                  ),
                if (showLabels)
                  Positioned(
                    left: 9,
                    right: 9,
                    bottom: 8,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                        if (item.subtitle.isNotEmpty)
                          Text(
                            item.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.72),
                              fontSize: 10,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMixesDialPage(
    BuildContext context,
    List<Playlist> playlists,
    int cols,
    bool showLabels,
    double aspectRatio,
    ThemeProvider theme,
  ) {
    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: aspectRatio,
      ),
      itemCount: playlists.length,
      itemBuilder: (context, index) {
        final pl = playlists[index];
        final cover = pl.cover.isNotEmpty
            ? pl.cover
            : (pl.tracks.isNotEmpty ? pl.tracks.first.image : '');
        return GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => PlaylistDetailScreen(playlist: pl)),
          ),
          child: Container(
            decoration: BoxDecoration(
              color: theme.surfaceColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: theme.borderColor, width: 0.9),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (cover.isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: cover,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => Container(
                      color: theme.surfaceElevated,
                      child: Icon(Icons.auto_awesome_rounded, color: theme.accent, size: 32),
                    ),
                  )
                else
                  Container(
                    color: theme.surfaceElevated,
                    child: Icon(Icons.queue_music_rounded, color: theme.accent, size: 32),
                  ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.85),
                        ],
                        stops: const [0.4, 1.0],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 7,
                  left: 7,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: theme.accent.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'MIX',
                      style: TextStyle(
                        color: Colors.black,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 9,
                  right: 9,
                  bottom: 8,
                  child: Text(
                    pl.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildArtistDialPage(
    BuildContext context,
    List<ArtistSummary> artists,
    int cols,
    ThemeProvider theme,
  ) {
    if (artists.isEmpty) {
      return Center(
        child: Text(
          'Play a few songs to populate your Artist Dial',
          style: TextStyle(color: theme.textMuted, fontSize: 13),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.88,
      ),
      itemCount: artists.length,
      itemBuilder: (context, index) {
        final artist = artists[index];
        return GestureDetector(
          onTap: () => widget.onArtistSelected(artist.name),
          child: Column(
            children: [
              Expanded(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: theme.accent.withValues(alpha: 0.45), width: 1.6),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: theme.isLight ? 0.1 : 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: artist.image.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: artist.image,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) => _artistPlaceholder(artist.name, theme),
                          )
                        : _artistPlaceholder(artist.name, theme),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                artist.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: theme.textPrimary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _tileFallback(DialItem item, ThemeProvider theme) {
    final icon = item.type == DialItemType.playlist
        ? Icons.queue_music_rounded
        : (item.type == DialItemType.artist
            ? Icons.person_rounded
            : Icons.music_note_rounded);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            theme.accent.withValues(alpha: 0.4),
            theme.accentSecondary.withValues(alpha: 0.25),
            theme.surfaceElevated,
          ],
        ),
      ),
      child: Icon(icon, color: Colors.white70, size: 34),
    );
  }

  Widget _artistPlaceholder(String name, ThemeProvider theme) {
    return Container(
      color: theme.surfaceElevated,
      child: Center(
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : '?',
          style: TextStyle(
            color: theme.accent,
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
