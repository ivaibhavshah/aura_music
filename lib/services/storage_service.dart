import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/playlist.dart';
import '../models/song.dart';
import '../models/dial_item.dart';

class StorageService {
  static const String _keyPlaylists = 'aura_playlists';
  static const String _keyLiked = 'aura_liked_songs';
  static const String _keyRecent = 'aura_recent_songs';
  static const String _keyDownloaded = 'aura_downloaded_songs';
  static const String _keyPlayCounts = 'aura_play_counts';
  static const String _keyQuality = 'aura_audio_quality';
  static const String _keyPinnedDials = 'aura_pinned_dials_v1';
  static const String _keyVersionFlag = 'aura_playlists_v3_verified';

  static Future<List<Playlist>> loadPlaylists() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hasUpgraded = prefs.getBool(_keyVersionFlag) ?? false;
      final raw = prefs.getString(_keyPlaylists);

      if (raw == null || !hasUpgraded) {
        final def = _defaultPlaylists();
        await savePlaylists(def);
        await prefs.setBool(_keyVersionFlag, true);
        return def;
      }

      final list = json.decode(raw) as List<dynamic>;
      final playlists = list.map((p) => Playlist.fromJson(p as Map<String, dynamic>)).toList();
      return playlists.isNotEmpty ? playlists : _defaultPlaylists();
    } catch (e) {
      return _defaultPlaylists();
    }
  }

  static Future<void> savePlaylists(List<Playlist> playlists) async {
    final prefs = await SharedPreferences.getInstance();
    final data = playlists.map((p) => p.toJson()).toList();
    await prefs.setString(_keyPlaylists, json.encode(data));
  }

  static Future<List<Song>> loadLikedSongs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keyLiked);
      if (raw == null) return [];
      final list = json.decode(raw) as List<dynamic>;
      return list.map((s) => Song.fromJson(s as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveLikedSongs(List<Song> songs) async {
    final prefs = await SharedPreferences.getInstance();
    final data = songs.map((s) => s.toJson()).toList();
    await prefs.setString(_keyLiked, json.encode(data));
  }

  static Future<List<Song>> loadRecentSongs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keyRecent);
      if (raw == null) return [];
      final list = json.decode(raw) as List<dynamic>;
      return list.map((s) => Song.fromJson(s as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveRecentSongs(List<Song> songs) async {
    final prefs = await SharedPreferences.getInstance();
    final data = songs.map((s) => s.toJson()).toList();
    await prefs.setString(_keyRecent, json.encode(data));
  }

  static Future<List<Song>> loadMostPlayed({int limit = 25}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keyPlayCounts);
      if (raw == null) return [];
      final decoded = json.decode(raw) as Map<String, dynamic>;
      final entries = decoded.values
          .whereType<Map<String, dynamic>>()
          .where((e) => e['song'] is Map<String, dynamic>)
          .toList();
      entries.sort((a, b) => ((b['count'] as num?) ?? 0).compareTo((a['count'] as num?) ?? 0));
      return entries
          .take(limit)
          .map((e) => Song.fromJson(e['song'] as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<List<Song>> incrementPlayCount(Song song, {int limit = 25}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keyPlayCounts);
      final Map<String, dynamic> map =
          raw != null ? Map<String, dynamic>.from(json.decode(raw) as Map) : {};
      final key = song.id.isNotEmpty
          ? song.id
          : '${song.title.toLowerCase()}|${song.artist.toLowerCase()}';
      final existing = map[key] as Map<String, dynamic>?;
      final nextCount = ((existing?['count'] as num?)?.toInt() ?? 0) + 1;
      map[key] = {
        'count': nextCount,
        'song': song.toJson(),
      };
      // Keep map bounded to top 60 entries
      if (map.length > 60) {
        final sorted = map.entries.toList()
          ..sort((a, b) => (((b.value as Map)['count'] as num?) ?? 0)
              .compareTo(((a.value as Map)['count'] as num?) ?? 0));
        final trimmed = Map<String, dynamic>.fromEntries(sorted.take(60));
        await prefs.setString(_keyPlayCounts, json.encode(trimmed));
      } else {
        await prefs.setString(_keyPlayCounts, json.encode(map));
      }
      return await loadMostPlayed(limit: limit);
    } catch (_) {
      return await loadMostPlayed(limit: limit);
    }
  }

  static Future<List<Song>> loadDownloadedSongs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keyDownloaded);
      if (raw == null) return [];
      final list = json.decode(raw) as List<dynamic>;
      return list.map((s) => Song.fromJson(s as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveDownloadedSongs(List<Song> songs) async {
    final prefs = await SharedPreferences.getInstance();
    final data = songs.map((s) => s.toJson()).toList();
    await prefs.setString(_keyDownloaded, json.encode(data));
  }

  static Future<String> loadAudioQuality() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyQuality) ?? '320';
  }

  static Future<void> saveAudioQuality(String quality) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyQuality, quality);
  }

  static Future<List<DialItem>> loadPinnedDials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keyPinnedDials);
      if (raw == null) return [];
      final list = json.decode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(DialItem.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> savePinnedDials(List<DialItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final data = items.map((d) => d.toJson()).toList();
    await prefs.setString(_keyPinnedDials, json.encode(data));
  }

  static List<Playlist> _defaultPlaylists() {
    return [
      Playlist(
        id: 'pl_classical_ragas',
        name: 'Timeless Classical & Ragas 🪕',
        cover: 'https://c.saavncdn.com/368/Pt-Hariprasad-Chaurasia-Flute-Hindi-2000-20200919143940-500x500.jpg',
        tracks: [
          Song(id: 'qtQWu2CF', title: 'Ahir Lalit - Flute Raga', artist: 'Pandit Hariprasad Chaurasia', album: 'Pt. Hariprasad Chaurasia - Flute', image: 'https://c.saavncdn.com/368/Pt-Hariprasad-Chaurasia-Flute-Hindi-2000-20200919143940-500x500.jpg', duration: 420),
          Song(id: 's_clN6u8', title: 'Mishra Piloo Gat - Sitar', artist: 'Pandit Ravi Shankar', album: 'Monument of Strings', image: 'https://c.saavncdn.com/705/Ravi-Shankar-Monument-Of-Strings-Sitar-1991-500x500.jpg', duration: 380),
          Song(id: 'Ce5aLgnq', title: 'Jaijaiwanti - Flute Melody', artist: 'Pandit Hariprasad Chaurasia', album: 'Pt. Hariprasad Chaurasia - Flute', image: 'https://c.saavncdn.com/368/Pt-Hariprasad-Chaurasia-Flute-Hindi-2000-20200919143940-500x500.jpg', duration: 360),
          Song(id: 'IpxeqiRd', title: 'Raga Shuddha Sarang', artist: 'Pandit Hariprasad Chaurasia', album: 'Classical Masterpieces', image: 'https://c.saavncdn.com/368/Pt-Hariprasad-Chaurasia-Flute-Hindi-2000-20200919143940-500x500.jpg', duration: 410),
        ],
      ),
      Playlist(
        id: 'pl_ghazals',
        name: 'Soulful Ghazals & Mehfil ☕',
        cover: 'https://c.saavncdn.com/974/The-Very-Best-Of-Jagjit-Singh-Hindi-2016-500x500.jpg',
        tracks: [
          Song(id: 'D1OE3B1D', title: 'Hothon Se Chhu Lo Tum', artist: 'Jagjit Singh', album: 'Prem Geet', image: 'https://c.saavncdn.com/974/The-Very-Best-Of-Jagjit-Singh-Hindi-2016-500x500.jpg', duration: 298),
          Song(id: 'g2', title: 'Hoshwalon Ko Khabar Kya', artist: 'Jagjit Singh', album: 'Sarfarosh', image: 'https://c.saavncdn.com/974/The-Very-Best-Of-Jagjit-Singh-Hindi-2016-500x500.jpg', duration: 302),
          Song(id: 'g3', title: 'Koi Fariyaad', artist: 'Jagjit Singh', album: 'Tum Bin', image: 'https://c.saavncdn.com/974/The-Very-Best-Of-Jagjit-Singh-Hindi-2016-500x500.jpg', duration: 375),
          Song(id: 'g4', title: 'Chupke Chupke Raat Din', artist: 'Ghulam Ali', album: 'Mehfil-E-Ghazal', image: 'https://c.saavncdn.com/974/The-Very-Best-Of-Jagjit-Singh-Hindi-2016-500x500.jpg', duration: 340),
        ],
      ),
      Playlist(
        id: 'pl_bollywood_gold',
        name: 'Bollywood Golden Era 📻',
        cover: 'https://c.saavncdn.com/821/Blackmail-Hindi-1973-20190924060932-500x500.jpg',
        tracks: [
          Song(id: '9rY8kaPt', title: 'Pal Pal Dil Ke Paas', artist: 'Kishore Kumar', album: 'Blackmail', image: 'https://c.saavncdn.com/821/Blackmail-Hindi-1973-20190924060932-500x500.jpg', duration: 329),
          Song(id: 'b2', title: 'Lag Ja Gale Se Phir', artist: 'Lata Mangeshkar', album: 'Woh Kaun Thi', image: 'https://c.saavncdn.com/832/Kishore-Kumar-Romantic-Hits-Hindi-2018-20180802-500x500.jpg', duration: 259),
          Song(id: 'b3', title: 'O Mere Dil Ke Chain', artist: 'Kishore Kumar, R.D. Burman', album: 'Mere Jeevan Saathi', image: 'https://c.saavncdn.com/832/Kishore-Kumar-Romantic-Hits-Hindi-2018-20180802-500x500.jpg', duration: 278),
          Song(id: 'b4', title: 'Likhe Jo Khat Tujhe', artist: 'Mohammed Rafi', album: 'Kanyadaan', image: 'https://c.saavncdn.com/832/Kishore-Kumar-Romantic-Hits-Hindi-2018-20180802-500x500.jpg', duration: 275),
        ],
      ),
      Playlist(
        id: 'pl_peaceful_piano',
        name: 'Pure Acoustic & Piano 🎹',
        cover: 'https://c.saavncdn.com/817/Relaxing-Summer-Piano-Unknown-2026-20260623201044-500x500.jpg',
        tracks: [
          Song(id: 'Le8tFNaF', title: 'Una Mattina', artist: 'Ludovico Einaudi', album: 'The Intouchables', image: 'https://c.saavncdn.com/817/Relaxing-Summer-Piano-Unknown-2026-20260623201044-500x500.jpg', duration: 206),
          Song(id: 'p2', title: 'Nuvole Bianche', artist: 'Ludovico Einaudi', album: 'In A Time Lapse', image: 'https://c.saavncdn.com/393/In-A-Time-Lapse-English-2013-500x500.jpg', duration: 358),
          Song(id: 'p3', title: 'River Flows In You', artist: 'Yiruma', album: 'First Love', image: 'https://c.saavncdn.com/393/In-A-Time-Lapse-English-2013-500x500.jpg', duration: 188),
          Song(id: 'p4', title: 'Time (Inception)', artist: 'Hans Zimmer', album: 'Inception Soundtrack', image: 'https://c.saavncdn.com/393/In-A-Time-Lapse-English-2013-500x500.jpg', duration: 275),
        ],
      ),
      Playlist(
        id: 'pl_romantic_melodies',
        name: 'Romantic Melodies & Chill 🌿',
        cover: 'https://c.saavncdn.com/092/Jab-We-Met-Hindi-2007-20190506140510-500x500.jpg',
        tracks: [
          Song(id: 'r1', title: 'Tum Se Hi', artist: 'Mohit Chauhan, Pritam', album: 'Jab We Met', image: 'https://c.saavncdn.com/092/Jab-We-Met-Hindi-2007-20190506140510-500x500.jpg', duration: 323),
          Song(id: 'r2', title: 'Kesariya', artist: 'Arijit Singh, Pritam', album: 'Brahmastra', image: 'https://c.saavncdn.com/092/Jab-We-Met-Hindi-2007-20190506140510-500x500.jpg', duration: 268),
          Song(id: 'r3', title: 'Baarishein', artist: 'Anuv Jain', album: 'Baarishein', image: 'https://c.saavncdn.com/092/Jab-We-Met-Hindi-2007-20190506140510-500x500.jpg', duration: 207),
          Song(id: 'r4', title: 'Raabta', artist: 'Arijit Singh, Shreya Ghoshal', album: 'Agent Vinod', image: 'https://c.saavncdn.com/092/Jab-We-Met-Hindi-2007-20190506140510-500x500.jpg', duration: 243),
        ],
      ),
      Playlist(
        id: 'pl_desi_hiphop',
        name: 'Urban Beats & Hip-Hop 👑',
        cover: 'https://c.saavncdn.com/402/No-Cap-Hindi-2021-20260605065704-500x500.jpg',
        tracks: [
          Song(id: 'h1', title: 'No Cap', artist: 'KR\$NA', album: 'No Cap', image: 'https://c.saavncdn.com/402/No-Cap-Hindi-2021-20260605065704-500x500.jpg', duration: 187),
          Song(id: 'h2', title: 'Khatta Flow', artist: 'Seedhe Maut, KR\$NA', album: 'N', image: 'https://c.saavncdn.com/402/No-Cap-Hindi-2021-20260605065704-500x500.jpg', duration: 220),
          Song(id: 'h3', title: 'Mirchi', artist: 'DIVINE, MC Altaf, Phenom', album: 'Punya Paap', image: 'https://c.saavncdn.com/402/No-Cap-Hindi-2021-20260605065704-500x500.jpg', duration: 218),
          Song(id: 'h4', title: 'Brown Munde', artist: 'AP Dhillon, Gurinder Gill', album: 'Brown Munde', image: 'https://c.saavncdn.com/402/No-Cap-Hindi-2021-20260605065704-500x500.jpg', duration: 254),
        ],
      ),
    ];
  }
}
