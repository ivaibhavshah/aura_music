import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/playlist.dart';
import '../models/song.dart';

class StorageService {
  static const String _keyPlaylists = 'aura_playlists';
  static const String _keyLiked = 'aura_liked_songs';
  static const String _keyRecent = 'aura_recent_songs';
  static const String _keyQuality = 'aura_audio_quality';
  static const String _keyVersionFlag = 'aura_playlists_v2_diverse';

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

      // If user had only the 2 legacy hip hop presets, upgrade to balanced collection
      final isOnlyLegacy = playlists.isNotEmpty &&
          playlists.every((p) => p.id == 'pl_punjabi_bass' || p.id == 'pl_desi_hiphop');

      if (isOnlyLegacy) {
        final def = _defaultPlaylists();
        await savePlaylists(def);
        await prefs.setBool(_keyVersionFlag, true);
        return def;
      }

      return playlists;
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

  static Future<String> loadAudioQuality() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyQuality) ?? '320';
  }

  static Future<void> saveAudioQuality(String quality) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyQuality, quality);
  }

  static List<Playlist> _defaultPlaylists() {
    return [
      Playlist(
        id: 'pl_classical_ragas',
        name: 'Timeless Classical & Ragas 🪕',
        cover: 'https://c.saavncdn.com/182/Call-Of-The-Valley-Hindi-1995-20201124110825-500x500.jpg',
        tracks: [
          Song(id: 'c1', title: 'Raga Mishra Piloo (Flute & Sitar)', artist: 'Pt. Hariprasad Chaurasia, Pt. Ravi Shankar', image: 'https://c.saavncdn.com/182/Call-Of-The-Valley-Hindi-1995-20201124110825-500x500.jpg', duration: 420),
          Song(id: 'c2', title: 'Morning Raga - Bhairav', artist: 'Ustad Bismillah Khan, Zakir Hussain', image: 'https://c.saavncdn.com/182/Call-Of-The-Valley-Hindi-1995-20201124110825-500x500.jpg', duration: 360),
          Song(id: 'c3', title: 'Call of the Valley', artist: 'Pt. Shiv Kumar Sharma, Hariprasad Chaurasia', image: 'https://c.saavncdn.com/182/Call-Of-The-Valley-Hindi-1995-20201124110825-500x500.jpg', duration: 410),
          Song(id: 'c4', title: 'Bhoopali Raga (Santoor Melody)', artist: 'Pt. Shiv Kumar Sharma', image: 'https://c.saavncdn.com/182/Call-Of-The-Valley-Hindi-1995-20201124110825-500x500.jpg', duration: 310),
        ],
      ),
      Playlist(
        id: 'pl_ghazals',
        name: 'Soulful Ghazals & Mehfil ☕',
        cover: 'https://c.saavncdn.com/974/The-Very-Best-Of-Jagjit-Singh-Hindi-2016-500x500.jpg',
        tracks: [
          Song(id: 'g1', title: 'Hothon Se Chhoo Lo Tum', artist: 'Jagjit Singh', image: 'https://c.saavncdn.com/974/The-Very-Best-Of-Jagjit-Singh-Hindi-2016-500x500.jpg', duration: 298),
          Song(id: 'g2', title: 'Jhuki Jhuki Si Nazar', artist: 'Jagjit Singh', image: 'https://c.saavncdn.com/974/The-Very-Best-Of-Jagjit-Singh-Hindi-2016-500x500.jpg', duration: 302),
          Song(id: 'g3', title: 'Ranjish Hi Sahi', artist: 'Mehdi Hassan', image: 'https://c.saavncdn.com/974/The-Very-Best-Of-Jagjit-Singh-Hindi-2016-500x500.jpg', duration: 375),
          Song(id: 'g4', title: 'Chupke Chupke Raat Din', artist: 'Ghulam Ali', image: 'https://c.saavncdn.com/974/The-Very-Best-Of-Jagjit-Singh-Hindi-2016-500x500.jpg', duration: 340),
        ],
      ),
      Playlist(
        id: 'pl_bollywood_gold',
        name: 'Bollywood Golden Era 📻',
        cover: 'https://c.saavncdn.com/832/Kishore-Kumar-Romantic-Hits-Hindi-2018-20180802-500x500.jpg',
        tracks: [
          Song(id: 'b1', title: 'Pal Pal Dil Ke Paas', artist: 'Kishore Kumar', image: 'https://c.saavncdn.com/832/Kishore-Kumar-Romantic-Hits-Hindi-2018-20180802-500x500.jpg', duration: 329),
          Song(id: 'b2', title: 'Lag Ja Gale Se Phir', artist: 'Lata Mangeshkar', image: 'https://c.saavncdn.com/832/Kishore-Kumar-Romantic-Hits-Hindi-2018-20180802-500x500.jpg', duration: 259),
          Song(id: 'b3', title: 'Likhe Jo Khat Tujhe', artist: 'Mohammed Rafi', image: 'https://c.saavncdn.com/832/Kishore-Kumar-Romantic-Hits-Hindi-2018-20180802-500x500.jpg', duration: 275),
          Song(id: 'b4', title: 'O Mere Dil Ke Chain', artist: 'Kishore Kumar, R.D. Burman', image: 'https://c.saavncdn.com/832/Kishore-Kumar-Romantic-Hits-Hindi-2018-20180802-500x500.jpg', duration: 278),
        ],
      ),
      Playlist(
        id: 'pl_peaceful_piano',
        name: 'Pure Acoustic & Piano 🎹',
        cover: 'https://c.saavncdn.com/393/In-A-Time-Lapse-English-2013-500x500.jpg',
        tracks: [
          Song(id: 'p1', title: 'Nuvole Bianche', artist: 'Ludovico Einaudi', image: 'https://c.saavncdn.com/393/In-A-Time-Lapse-English-2013-500x500.jpg', duration: 358),
          Song(id: 'p2', title: 'River Flows In You', artist: 'Yiruma', image: 'https://c.saavncdn.com/393/In-A-Time-Lapse-English-2013-500x500.jpg', duration: 188),
          Song(id: 'p3', title: 'Time (Inception Theme)', artist: 'Hans Zimmer', image: 'https://c.saavncdn.com/393/In-A-Time-Lapse-English-2013-500x500.jpg', duration: 275),
          Song(id: 'p4', title: 'Kasoor (Acoustic)', artist: 'Prateek Kuhad', image: 'https://c.saavncdn.com/393/In-A-Time-Lapse-English-2013-500x500.jpg', duration: 197),
        ],
      ),
      Playlist(
        id: 'pl_romantic_melodies',
        name: 'Romantic Melodies & Chill 🌿',
        cover: 'https://c.saavncdn.com/092/Jab-We-Met-Hindi-2007-20190506140510-500x500.jpg',
        tracks: [
          Song(id: 'r1', title: 'Tum Se Hi', artist: 'Mohit Chauhan, Pritam', image: 'https://c.saavncdn.com/092/Jab-We-Met-Hindi-2007-20190506140510-500x500.jpg', duration: 323),
          Song(id: 'r2', title: 'Kesariya', artist: 'Arijit Singh, Pritam', image: 'https://c.saavncdn.com/092/Jab-We-Met-Hindi-2007-20190506140510-500x500.jpg', duration: 268),
          Song(id: 'r3', title: 'Baarishein', artist: 'Anuv Jain', image: 'https://c.saavncdn.com/092/Jab-We-Met-Hindi-2007-20190506140510-500x500.jpg', duration: 207),
          Song(id: 'r4', title: 'Raabta', artist: 'Arijit Singh, Shreya Ghoshal', image: 'https://c.saavncdn.com/092/Jab-We-Met-Hindi-2007-20190506140510-500x500.jpg', duration: 243),
        ],
      ),
      Playlist(
        id: 'pl_desi_hiphop',
        name: 'Urban Beats & Hip-Hop 👑',
        cover: 'https://c.saavncdn.com/402/No-Cap-Hindi-2021-20260605065704-500x500.jpg',
        tracks: [
          Song(id: 'h1', title: 'No Cap', artist: 'KR\$NA', image: 'https://c.saavncdn.com/402/No-Cap-Hindi-2021-20260605065704-500x500.jpg', duration: 187),
          Song(id: 'h2', title: 'Khatta Flow', artist: 'Seedhe Maut, KR\$NA', image: 'https://c.saavncdn.com/402/No-Cap-Hindi-2021-20260605065704-500x500.jpg', duration: 220),
          Song(id: 'h3', title: 'Mirchi', artist: 'DIVINE, MC Altaf, Phenom', image: 'https://c.saavncdn.com/402/No-Cap-Hindi-2021-20260605065704-500x500.jpg', duration: 218),
          Song(id: 'h4', title: 'Brown Munde', artist: 'AP Dhillon, Gurinder Gill', image: 'https://c.saavncdn.com/402/No-Cap-Hindi-2021-20260605065704-500x500.jpg', duration: 254),
        ],
      ),
    ];
  }
}
