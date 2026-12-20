import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/song.dart';
import '../models/playlist.dart';
import '../models/update_info.dart';
import '../providers/music_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/import_playlist_dialog.dart';
import '../widgets/update_dialog.dart';
import '../widgets/speed_dial_hub.dart';
import '../services/saavn_service.dart';
import '../services/update_service.dart';
import '../models/genre.dart';
import '../widgets/genre_card.dart';
import '../widgets/mini_player.dart';
import 'customize_screen.dart';
import 'playlist_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  AppUpdateInfo? _availableUpdate;
  List<NewReleaseItem> _newReleases = [];
  bool _loadingReleases = true;
  bool _openingRelease = false;
  DateTime? _lastUpdateCheckAt;
  String? _activeMood;
  bool _rollingLucky = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<MusicProvider>().refreshPlaylists();
        _checkUpdateSilently();
        _loadNewReleases();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final now = DateTime.now();
      if (_lastUpdateCheckAt == null ||
          now.difference(_lastUpdateCheckAt!) > const Duration(minutes: 2)) {
        _checkUpdateSilently();
      }
    }
  }

  Future<void> _loadNewReleases() async {
    try {
      final quality = context.read<MusicProvider>().audioQuality;
      final items = await SaavnService.fetchNewReleases(quality: quality);
      if (mounted) {
        setState(() {
          _newReleases = items;
          _loadingReleases = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loadingReleases = false);
      }
    }
  }

  Future<void> _openOrPlayRelease(NewReleaseItem item, {bool playImmediately = false}) async {
    final provider = context.read<MusicProvider>();
    if (item.song != null) {
      final releaseSongs = _newReleases
          .where((r) => r.song != null)
          .map((r) => r.song!)
          .toList();
      final idx = releaseSongs.indexWhere((s) => s.id == item.song!.id);
      await provider.playSong(
        item.song!,
        queue: releaseSongs.isNotEmpty ? releaseSongs : [item.song!],
        index: idx >= 0 ? idx : 0,
      );
      return;
    }

    if (item.permaUrl.isEmpty || _openingRelease) return;
    setState(() => _openingRelease = true);
    try {
      final playlist = await SaavnService.fetchPlaylistOrAlbum(
        item.permaUrl,
        quality: provider.audioQuality,
      );
      if (!mounted) return;
      if (playlist != null && playlist.tracks.isNotEmpty) {
        if (playImmediately) {
          await provider.playSong(playlist.tracks.first, queue: playlist.tracks, index: 0);
        } else {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PlaylistDetailScreen(playlist: playlist),
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load release tracks.')),
        );
      }
    } finally {
      if (mounted) setState(() => _openingRelease = false);
    }
  }

  Future<void> _checkUpdateSilently() async {
    _lastUpdateCheckAt = DateTime.now();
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



  Future<void> _handleFeelingLucky() async {
    if (_rollingLucky) return;
    setState(() => _rollingLucky = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final song = await context.read<MusicProvider>().playFeelingLucky();
      if (mounted && song != null) {
        messenger.showSnackBar(
          SnackBar(content: Text('Feeling Lucky: ${song.title} • ${song.artist}')),
        );
      }
    } finally {
      if (mounted) setState(() => _rollingLucky = false);
    }
  }

  Future<void> _handleMoodTap(String mood) async {
    setState(() => _activeMood = mood);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await context.read<MusicProvider>().playMoodMix(mood);
    if (mounted) {
      if (ok) {
        messenger.showSnackBar(
          SnackBar(content: Text('Playing $mood mix')),
        );
      }
    }
  }

  Future<void> _handleArtistSelected(String artistName) async {
    final music = context.read<MusicProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final songs = await SaavnService.search(artistName, quality: music.audioQuality);
      if (songs.isNotEmpty) {
        await music.playSong(songs.first, queue: songs, index: 0);
        if (mounted) {
          messenger.showSnackBar(
            SnackBar(content: Text('Playing $artistName Radio')),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Could not load tracks for $artistName')),
        );
      }
    }
  }

  Widget _buildMoodBadges(ThemeProvider theme) {
    const moods = [
      ('Workout', Icons.fitness_center_rounded),
      ('Energize', Icons.bolt_rounded),
      ('Feel good', Icons.wb_sunny_rounded),
      ('Relax', Icons.spa_rounded),
      ('Autoplay', Icons.auto_awesome_rounded),
    ];

    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        itemCount: moods.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final mood = moods[index].$1;
          final icon = moods[index].$2;
          final active = _activeMood == mood;
          return GestureDetector(
            onTap: () => _handleMoodTap(mood),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: active
                    ? theme.accent.withValues(alpha: 0.22)
                    : theme.surfaceColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: active ? theme.accent : theme.borderColor,
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 15,
                    color: active ? theme.accent : theme.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    mood,
                    style: TextStyle(
                      color: active ? theme.accent : theme.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSongShelf({
    required String title,
    required IconData icon,
    required List<Song> songs,
    String? subtitleAction,
    VoidCallback? onHeaderTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(icon, color: const Color(0xFF10B981), size: 20),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              if (subtitleAction != null && onHeaderTap != null)
                GestureDetector(
                  onTap: onHeaderTap,
                  child: Text(
                    subtitleAction,
                    style: const TextStyle(
                      color: Color(0xFF10B981),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          height: 190,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: songs.length > 15 ? 15 : songs.length,
            itemBuilder: (context, index) {
              final song = songs[index];
              return GestureDetector(
                onTap: () => context.read<MusicProvider>().playSong(
                      song,
                      queue: songs,
                      index: index,
                    ),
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
                            child: song.image.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: song.image,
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
                                      color: const Color(0xFF161B26),
                                      child: const Icon(Icons.music_note_rounded, color: Color(0xFF10B981), size: 44),
                                    ),
                                  )
                                : Container(
                                    width: 140,
                                    height: 140,
                                    color: const Color(0xFF161B26),
                                    child: const Icon(Icons.music_note_rounded, color: Color(0xFF10B981), size: 44),
                                  ),
                          ),
                          Positioned(
                            right: 8,
                            bottom: 8,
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
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        song.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white38, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final recent = context.select<MusicProvider, List<Song>>((p) => p.recentSongs);
    final mostPlayed = context.select<MusicProvider, List<Song>>((p) => p.mostPlayedSongs);
    final playlists = context.select<MusicProvider, List<Playlist>>((p) => p.playlists);
    final audioQuality = context.select<MusicProvider, String>((p) => p.audioQuality);
    final theme = ThemeProvider.maybeWatch(context);

    return Scaffold(
      backgroundColor: theme.background,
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
                              gradient: LinearGradient(
                                colors: [theme.accent, theme.accentSecondary],
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.graphic_eq_rounded, color: Colors.black, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              'Aura Music',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: theme.textPrimary,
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
                        // Update Available Badge
                        if (_availableUpdate != null && _availableUpdate!.hasUpdate) ...[
                          InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => UpdateDialog.show(context, _availableUpdate!),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: theme.accent.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: theme.accent.withValues(alpha: 0.4)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.system_update_rounded, color: theme.accent, size: 14),
                                  const SizedBox(width: 5),
                                  Text(
                                    'v${_availableUpdate!.latestVersion}',
                                    style: TextStyle(
                                      color: theme.accent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        // I'm Feeling Lucky Die
                        IconButton(
                          tooltip: "I'm Feeling Lucky",
                          onPressed: _handleFeelingLucky,
                          visualDensity: VisualDensity.compact,
                          icon: _rollingLucky
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: theme.accent,
                                  ),
                                )
                              : Icon(Icons.casino_rounded, color: theme.accent, size: 22),
                        ),
                        // Customize Button
                        IconButton(
                          tooltip: 'Customize Theme & Dials',
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const CustomizeScreen()),
                            );
                          },
                          visualDensity: VisualDensity.compact,
                          icon: Icon(Icons.palette_outlined, color: theme.textPrimary, size: 22),
                        ),
                        // Quality Chip
                        InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => _showQualityPicker(context),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: theme.surfaceColor,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: theme.borderColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.high_quality_rounded, color: theme.accent, size: 15),
                                const SizedBox(width: 4),
                                Text(
                                  '${audioQuality}k',
                                  style: TextStyle(
                                    color: theme.textPrimary,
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
                        child: Text('Retry', style: TextStyle(color: theme.textPrimary, fontSize: 12)),
                      ),
                    ],
                  ),
                ),
              ),

            // Dial Home Mood Badges
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 2),
                child: _buildMoodBadges(theme),
              ),
            ),

            // Swipeable Speed Dial / Mixes Dial / Artist Dial
            SliverToBoxAdapter(
              child: SpeedDialHub(
                onArtistSelected: _handleArtistSelected,
              ),
            ),

            // Jump Back In (Previously Played Songs)
            if (recent.isNotEmpty)
              SliverToBoxAdapter(
                child: _buildSongShelf(
                  title: 'Jump Back In',
                  icon: Icons.history_rounded,
                  songs: recent,
                  subtitleAction: 'See all',
                  onHeaderTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PlaylistDetailScreen(
                        playlist: Playlist(
                          id: 'recently_played',
                          name: 'Recently Played',
                          cover: recent.first.image,
                          tracks: recent,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // On Repeat (Most Played)
            if (mostPlayed.isNotEmpty)
              SliverToBoxAdapter(
                child: _buildSongShelf(
                  title: 'On Repeat • Most Played',
                  icon: Icons.local_fire_department_rounded,
                  songs: mostPlayed,
                  subtitleAction: 'Open mix',
                  onHeaderTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PlaylistDetailScreen(
                        playlist: Playlist(
                          id: 'most_played',
                          name: 'On Repeat • Most Played',
                          cover: mostPlayed.first.image,
                          tracks: mostPlayed,
                        ),
                      ),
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

            // Release Radar / New Releases Section
            if (_loadingReleases || _newReleases.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.radar_rounded, color: Color(0xFF10B981), size: 20),
                          SizedBox(width: 8),
                          Text(
                            'Release Radar',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      if (_openingRelease)
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF10B981)),
                        )
                      else
                        const Text(
                          'Fresh drops',
                          style: TextStyle(color: Colors.white38, fontSize: 12),
                        ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 194,
                  child: _loadingReleases
                      ? ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: 5,
                          itemBuilder: (_, __) => Container(
                            width: 140,
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 140,
                                  height: 140,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF161B26),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  width: 100,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF161B26),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _newReleases.length,
                          itemBuilder: (context, index) {
                            final item = _newReleases[index];
                            final badgeText = item.type == 'song'
                                ? 'SINGLE'
                                : item.type == 'album'
                                    ? 'ALBUM'
                                    : 'RADAR';
                            return GestureDetector(
                              onTap: () => _openOrPlayRelease(item),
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
                                          child: item.image.isNotEmpty
                                              ? CachedNetworkImage(
                                                  imageUrl: item.image,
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
                                                    color: const Color(0xFF161B26),
                                                    child: const Icon(Icons.album_rounded, color: Color(0xFF10B981), size: 44),
                                                  ),
                                                )
                                              : Container(
                                                  width: 140,
                                                  height: 140,
                                                  color: const Color(0xFF161B26),
                                                  child: const Icon(Icons.album_rounded, color: Color(0xFF10B981), size: 44),
                                                ),
                                        ),
                                        Positioned(
                                          left: 8,
                                          top: 8,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(alpha: 0.72),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              badgeText,
                                              style: const TextStyle(
                                                color: Color(0xFF10B981),
                                                fontSize: 9,
                                                fontWeight: FontWeight.bold,
                                                letterSpacing: 0.6,
                                              ),
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          right: 8,
                                          bottom: 8,
                                          child: GestureDetector(
                                            onTap: () => _openOrPlayRelease(item, playImmediately: true),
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
                                      item.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      item.subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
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
            ],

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

            // Import Quick Banner
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF065F46), Color(0xFF0F172A)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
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
                          color: Colors.black.withValues(alpha: 0.3),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.library_music_rounded, color: Color(0xFF10B981), size: 36),
                      ),
                    ],
                  ),
                ),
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
