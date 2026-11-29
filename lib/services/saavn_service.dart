import 'dart:convert';
import 'package:dart_des/dart_des.dart';
import 'package:http/http.dart' as http;
import '../models/playlist.dart';
import '../models/song.dart';

class SaavnService {
  static const String _key = '38346591';
  static final DES _des = DES(
    key: utf8.encode(_key),
    mode: DESMode.ECB,
    paddingType: DESPaddingType.PKCS7,
  );

  /// Decrypts JioSaavn's Base64 encrypted_media_url into direct CDN stream URL
  static String? decryptMediaUrl(String? encryptedUrl, {String quality = '320'}) {
    if (encryptedUrl == null || encryptedUrl.isEmpty) return null;
    try {
      final encryptedBytes = base64.decode(encryptedUrl);
      final decryptedBytes = _des.decrypt(encryptedBytes);
      final rawUrl = utf8.decode(decryptedBytes);
      return rawUrl.replaceAll('_96.mp4', '_$quality.mp4');
    } catch (e) {
      return null;
    }
  }

  /// Cleans HTML entities like &quot;, &#039;, &amp;
  static String unescapeHtml(String text) {
    return text
        .replaceAll('&quot;', '"')
        .replaceAll('&#039;', "'")
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ');
  }

  /// Searches JioSaavn API for songs
  static Future<List<Song>> search(String query, {String quality = '320'}) async {
    if (query.trim().isEmpty) return [];
    try {
      final encoded = Uri.encodeComponent(query.trim());
      final uri = Uri.parse(
        'https://www.jiosaavn.com/api.php?__call=search.getResults&_format=json&_marker=0&api_version=4&ctx=web6dot0&n=20&p=1&q=$encoded',
      );

      final response = await http.get(uri, headers: {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
      }).timeout(const Duration(seconds: 7));

      if (response.statusCode != 200) return [];

      final data = json.decode(utf8.decode(response.bodyBytes));
      final results = data['results'] as List<dynamic>?;
      if (results == null) return [];

      final List<Song> songs = [];
      for (final item in results) {
        final moreInfo = item['more_info'] as Map<String, dynamic>? ?? {};
        final enc = moreInfo['encrypted_media_url'] as String?;
        final streamUrl = decryptMediaUrl(enc, quality: quality);

        String img = (item['image'] as String? ?? '').replaceAll('150x150.jpg', '500x500.jpg');
        if (img.startsWith('http://')) {
          img = img.replaceFirst('http://', 'https://');
        }

        int dur = 0;
        final durRaw = moreInfo['duration'];
        if (durRaw != null) {
          dur = int.tryParse(durRaw.toString()) ?? 0;
        }

        songs.add(Song(
          id: item['id']?.toString() ?? '',
          title: unescapeHtml(item['title']?.toString() ?? 'Unknown Title'),
          artist: unescapeHtml(item['subtitle']?.toString() ?? 'Unknown Artist'),
          album: unescapeHtml(moreInfo['album']?.toString() ?? ''),
          duration: dur,
          image: img,
          streamUrl: streamUrl,
        ));
      }
      return Song.deduplicate(songs);
    } catch (e) {
      return [];
    }
  }

  /// Multi-tier resolver to match Spotify or external songs with JioSaavn 320kbps streams
  static Future<Song?> resolveTrack(String query, {String quality = '320'}) async {
    // Tier 1: Exact search
    final tier1 = await search(query, quality: quality);
    if (tier1.isNotEmpty) return tier1.first;

    // Tier 2: Strip secondary artists (after comma, &, ft., feat.)
    final clean1 = query
        .replaceAll(RegExp(r'[,&].*'), '')
        .replaceAll(RegExp(r'\s*(feat\.|ft\.).*', caseSensitive: false), '')
        .trim();
    if (clean1.isNotEmpty && clean1 != query) {
      final tier2 = await search(clean1, quality: quality);
      if (tier2.isNotEmpty) return tier2.first;
    }

    // Tier 3: Strip parentheses and bracket descriptors like (Remix), [Official Video]
    final clean2 = clean1
        .replaceAll(RegExp(r'\(.*?\)'), '')
        .replaceAll(RegExp(r'\[.*?\]'), '')
        .trim();
    if (clean2.isNotEmpty && clean2 != clean1) {
      final tier3 = await search(clean2, quality: quality);
      if (tier3.isNotEmpty) return tier3.first;
    }

    return null;
  }

  /// Extracts token from JioSaavn URL or returns raw token
  static String extractToken(String urlOrToken) {
    var raw = urlOrToken.trim();
    if (raw.endsWith('/')) {
      raw = raw.substring(0, raw.length - 1);
    }
    if (raw.contains('/')) {
      final parts = raw.split('/');
      return parts.last;
    }
    return raw;
  }

  /// Fetches playlist or album details and songs from JioSaavn
  static Future<Playlist?> fetchPlaylistOrAlbum(String urlOrToken, {String quality = '320'}) async {
    final token = extractToken(urlOrToken);
    if (token.isEmpty) return null;

    final isAlbum = urlOrToken.contains('/album/');
    final initialType = isAlbum ? 'album' : 'playlist';

    for (final type in [initialType, isAlbum ? 'playlist' : 'album']) {
      try {
        final uri = Uri.parse(
          'https://www.jiosaavn.com/api.php?__call=webapi.get&token=$token&type=$type&p=1&n=50&includeMetaTags=0&ctx=web6dot0&api_version=4&_format=json&_marker=0',
        );

        final response = await http.get(uri, headers: {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
        }).timeout(const Duration(seconds: 8));

        if (response.statusCode != 200 || !response.body.startsWith('{')) continue;

        final data = json.decode(utf8.decode(response.bodyBytes));
        final list = (data['list'] ?? data['songs']) as List<dynamic>?;
        if (list == null || list.isEmpty) continue;

        final title = unescapeHtml(data['title']?.toString() ?? 'JioSaavn Playlist');
        String cover = (data['image']?.toString() ?? '').replaceAll('150x150.jpg', '500x500.jpg');
        if (cover.startsWith('http://')) {
          cover = cover.replaceFirst('http://', 'https://');
        }

        final List<Song> tracks = [];
        for (final item in list) {
          final moreInfo = item['more_info'] as Map<String, dynamic>? ?? {};
          final enc = moreInfo['encrypted_media_url'] as String? ?? item['encrypted_media_url'] as String?;
          final streamUrl = decryptMediaUrl(enc, quality: quality);

          String img = (item['image'] as String? ?? '').replaceAll('150x150.jpg', '500x500.jpg');
          if (img.startsWith('http://')) {
            img = img.replaceFirst('http://', 'https://');
          }

          int dur = 0;
          final durRaw = moreInfo['duration'] ?? item['duration'];
          if (durRaw != null) {
            dur = int.tryParse(durRaw.toString()) ?? 0;
          }

          tracks.add(Song(
            id: item['id']?.toString() ?? 'saavn_${tracks.length}',
            title: unescapeHtml(item['title']?.toString() ?? 'Unknown Title'),
            artist: unescapeHtml(item['subtitle']?.toString() ?? 'Unknown Artist'),
            album: unescapeHtml(moreInfo['album']?.toString() ?? item['album']?.toString() ?? ''),
            duration: dur,
            image: img.isNotEmpty ? img : cover,
            streamUrl: streamUrl,
          ));
        }

        return Playlist(
          id: 'saavn_${DateTime.now().millisecondsSinceEpoch}',
          name: title,
          cover: cover,
          tracks: Song.deduplicate(tracks),
        );
      } catch (_) {}
    }
    return null;
  }

  static final List<_VibeProfile> _vibeProfiles = [
    _VibeProfile(
      name: 'devotional',
      keywords: [
        'bhajan', 'aarti', 'arti', 'chalisa', 'mantra', 'stotra', 'stuti',
        'kirtan', 'vandana', 'ashtakam', 'chetavani', 'rashmirathi', 'krishna',
        'radha', 'govind', 'shiva', 'shiv', 'mahadev', 'bholenath', 'hanuman',
        'ram', 'siyaram', 'ganesh', 'ganpati', 'durga', 'devi', 'gayatri',
        'bhakti', 'devotional', 'dev vani', 'iskcon', 'shloka', 'narayan', 'hari',
      ],
      artistSuffix: 'bhajan',
      fallbackQuery: 'hindi devotional bhajan',
      subThemeQueries: {
        'krishna': 'krishna bhajan hindi devotional',
        'radha': 'radha krishna bhajan hindi',
        'shiv': 'shiv bhajan mahadev hindi',
        'mahadev': 'shiv bhajan mahadev hindi',
        'bholenath': 'shiv bhajan mahadev hindi',
        'hanuman': 'hanuman bhajan chalisa hindi',
        'ram': 'ram bhajan hindi devotional',
        'ganesh': 'ganesh bhajan aarti hindi',
        'ganpati': 'ganesh bhajan aarti hindi',
      },
    ),
    _VibeProfile(
      name: 'classical',
      keywords: [
        'raga', 'raag', 'flute', 'bansuri', 'sitar', 'tabla', 'sarod',
        'santoor', 'classical', 'instrumental', 'hindustani', 'carnatic',
        'alaap', 'gat', 'pandit', 'ustad',
      ],
      artistSuffix: 'classical instrumental',
      fallbackQuery: 'indian classical raga instrumental',
    ),
    _VibeProfile(
      name: 'ghazal',
      keywords: [
        'ghazal', 'gazal', 'mehfil', 'jagjit', 'ghulam ali', 'pankaj udhas',
        'mehdi hassan', 'nazm',
      ],
      artistSuffix: 'ghazal',
      fallbackQuery: 'soulful hindi ghazals',
    ),
    _VibeProfile(
      name: 'sufi',
      keywords: [
        'sufi', 'qawwali', 'nusrat', 'rahat', 'kailash kher', 'khwaja',
        'kun faya', 'maula',
      ],
      artistSuffix: 'sufi',
      fallbackQuery: 'soulful sufi qawwali hindi',
    ),
    _VibeProfile(
      name: 'lofi',
      keywords: [
        'lofi', 'lo-fi', 'slowed', 'reverb', 'acoustic', 'unplugged',
        'chill', 'piano', 'ambient',
      ],
      artistSuffix: 'lofi',
      fallbackQuery: 'hindi lofi chill',
    ),
    _VibeProfile(
      name: 'hiphop',
      keywords: [
        'rap', 'hip hop', 'hip-hop', 'cypher', 'diss', 'freestyle',
        'kr\$na', 'seedhe maut', 'divine', 'emiway', 'raftaar', 'talha',
        'young stunners', 'mc stan',
      ],
      artistSuffix: 'rap',
      fallbackQuery: 'desi hip hop hindi rap',
    ),
    _VibeProfile(
      name: 'punjabi',
      keywords: [
        'punjabi', 'bhangra', 'sidhu', 'moose wala', 'karan aujla',
        'ap dhillon', 'shubh', 'diljit',
      ],
      artistSuffix: 'punjabi',
      fallbackQuery: 'punjabi hits',
    ),
    _VibeProfile(
      name: 'romantic',
      keywords: [
        'romantic', 'ishq', 'pyar', 'mohabbat', 'sad', 'dard', 'judai',
        'tanhai', 'bewafa',
      ],
      artistSuffix: 'romantic',
      fallbackQuery: 'hindi romantic melodies',
    ),
  ];

  static bool _containsWord(String text, String keyword) {
    return RegExp('(^|\\W)${RegExp.escape(keyword)}(\\W|\$)', caseSensitive: false).hasMatch(text);
  }

  /// Detects the musical vibe/mood of a song from its title, album, and artist.
  static String? detectVibeName(Song song) => _detectVibe(song)?.name;

  static _VibeProfile? _detectVibe(Song song) {
    final text = '${song.title} ${song.album} ${song.artist}'.toLowerCase();
    for (final profile in _vibeProfiles) {
      if (profile.keywords.any((kw) => _containsWord(text, kw))) {
        return profile;
      }
    }
    return null;
  }

  static bool _isGenericArtist(String artist) {
    final lower = artist.toLowerCase().trim();
    return lower.isEmpty ||
        lower == 'unknown artist' ||
        lower == 'various artists' ||
        lower == 'various' ||
        lower == 'youtube';
  }

  /// Builds vibe-aware search queries for autoplay recommendations.
  static List<String> buildRecommendationQueries(Song seedSong) {
    final cleanArtist = seedSong.artist.split(RegExp(r'[,&-]|ft\.|feat\.', caseSensitive: false))[0].trim();
    final hasArtist = !_isGenericArtist(cleanArtist);
    final vibe = _detectVibe(seedSong);

    if (vibe != null) {
      final text = '${seedSong.title} ${seedSong.album} ${seedSong.artist}'.toLowerCase();
      String vibeQuery = vibe.fallbackQuery;
      for (final entry in vibe.subThemeQueries.entries) {
        if (_containsWord(text, entry.key)) {
          vibeQuery = entry.value;
          break;
        }
      }
      return [
        if (hasArtist) '$cleanArtist ${vibe.artistSuffix}',
        vibeQuery,
      ];
    }

    if (hasArtist) {
      return ['$cleanArtist songs'];
    }
    final cleanTitle = Song.normalizeTitle(seedSong.title);
    return [cleanTitle.isNotEmpty ? cleanTitle : seedSong.title];
  }

  /// Fetches vibe-matched autoplay recommendations for [seedSong].
  static Future<List<Song>> getRecommendations(Song seedSong, {String quality = '320'}) async {
    final queries = buildRecommendationQueries(seedSong);
    final batches = await Future.wait(
      queries.map((q) => search(q, quality: quality)),
    );
    final combined = <Song>[];
    for (final batch in batches) {
      combined.addAll(batch);
    }
    return Song.deduplicate(combined)
        .where((s) => !Song.isSameTrack(s, seedSong))
        .toList();
  }

  /// Fetches live Release Radar / New Releases from JioSaavn launch data.
  static Future<List<NewReleaseItem>> fetchNewReleases({String quality = '320'}) async {
    try {
      final uri = Uri.parse(
        'https://www.jiosaavn.com/api.php?__call=webapi.getLaunchData&api_version=4&_format=json&_marker=0&ctx=web6dot0',
      );
      final response = await http.get(uri, headers: {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
      }).timeout(const Duration(seconds: 8));

      if (response.statusCode != 200) return [];
      final data = json.decode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;

      final rawItems = <dynamic>[
        ...?data['new_albums'] as List<dynamic>?,
        ...?data['new_trending'] as List<dynamic>?,
      ];

      final seenIds = <String>{};
      final releases = <NewReleaseItem>[];

      for (final raw in rawItems) {
        if (raw is! Map<String, dynamic>) continue;
        final type = (raw['type'] ?? '').toString();
        if (type != 'song' && type != 'album' && type != 'playlist') continue;

        final id = (raw['id'] ?? '').toString();
        final title = unescapeHtml((raw['title'] ?? '').toString());
        if (id.isEmpty || title.isEmpty || !seenIds.add('$type:$id')) continue;

        var img = (raw['image'] as String? ?? '').replaceAll('150x150.jpg', '500x500.jpg');
        if (img.startsWith('http://')) {
          img = img.replaceFirst('http://', 'https://');
        }

        final moreInfo = raw['more_info'] as Map<String, dynamic>? ?? {};
        final subtitle = unescapeHtml((raw['subtitle'] ?? moreInfo['music'] ?? '').toString());
        final permaUrl = (raw['perma_url'] ?? '').toString();

        Song? song;
        if (type == 'song') {
          final enc = moreInfo['encrypted_media_url'] as String?;
          final streamUrl = decryptMediaUrl(enc, quality: quality);
          if (streamUrl != null && streamUrl.isNotEmpty) {
            final dur = int.tryParse((moreInfo['duration'] ?? '0').toString()) ?? 0;
            song = Song(
              id: id,
              title: title,
              artist: subtitle.isNotEmpty ? subtitle.split(' - ').first : 'New Release',
              album: unescapeHtml((moreInfo['album'] ?? title).toString()),
              duration: dur,
              image: img,
              streamUrl: streamUrl,
            );
          }
        }

        releases.add(NewReleaseItem(
          id: id,
          type: type,
          title: title,
          subtitle: subtitle.isNotEmpty ? subtitle : (type == 'album' ? 'New Album' : 'Featured'),
          image: img,
          permaUrl: permaUrl,
          song: song,
        ));
        if (releases.length >= 20) break;
      }

      return releases;
    } catch (_) {
      return [];
    }
  }
}

class NewReleaseItem {
  final String id;
  final String type; // 'song', 'album', 'playlist'
  final String title;
  final String subtitle;
  final String image;
  final String permaUrl;
  final Song? song;

  const NewReleaseItem({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.image,
    required this.permaUrl,
    this.song,
  });
}

class _VibeProfile {
  final String name;
  final List<String> keywords;
  final String artistSuffix;
  final String fallbackQuery;
  final Map<String, String> subThemeQueries;

  const _VibeProfile({
    required this.name,
    required this.keywords,
    required this.artistSuffix,
    required this.fallbackQuery,
    this.subThemeQueries = const {},
  });
}
