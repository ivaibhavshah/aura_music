import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/playlist.dart';
import '../models/song.dart';
import 'saavn_service.dart';

class ServiceProfile {
  final String id;
  final String displayName;
  final String subtitle;
  final String imageUrl;

  const ServiceProfile({
    required this.id,
    required this.displayName,
    this.subtitle = '',
    this.imageUrl = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'displayName': displayName,
        'subtitle': subtitle,
        'imageUrl': imageUrl,
      };

  factory ServiceProfile.fromJson(Map<String, dynamic> json) => ServiceProfile(
        id: json['id']?.toString() ?? '',
        displayName: json['displayName']?.toString() ?? 'User',
        subtitle: json['subtitle']?.toString() ?? '',
        imageUrl: json['imageUrl']?.toString() ?? '',
      );
}

/// Dial-style JioSaavn session client using cookies captured from `www.jiosaavn.com`.
class SaavnSessionService {
  static const String _apiBase = 'https://www.jiosaavn.com/api.php';
  static const String _userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

  /// Returns true if the cookie string appears to contain a logged-in JioSaavn session.
  static bool hasSessionCookie(String rawCookies) {
    final trimmed = rawCookies.trim();
    if (trimmed.isEmpty) return false;
    return RegExp(r'(?:^|;\s*)(?:I|B|L|UID|GD|jiosaavn_token)=[^;\s]+')
        .hasMatch(trimmed);
  }

  /// Normalizes a pasted cookie string for HTTP `Cookie` headers.
  static String? normalizeCookieHeader(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty || !trimmed.contains('=')) return null;
    if (!hasSessionCookie(trimmed)) return null;
    return trimmed;
  }

  static Map<String, String> _headers(String cookieHeader) => {
        'Cookie': cookieHeader,
        'User-Agent': _userAgent,
        'Accept': 'application/json',
        'Referer': 'https://www.jiosaavn.com/',
      };

  /// Verifies the JioSaavn session and returns the user's profile when logged in.
  static Future<ServiceProfile?> fetchProfile(String cookieHeader) async {
    try {
      final uri = Uri.parse(
        '$_apiBase?__call=user.getUserDetails&_format=json&_marker=0&api_version=4&ctx=web6dot0',
      );
      final res = await http
          .get(uri, headers: _headers(cookieHeader))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;

      final data = json.decode(utf8.decode(res.bodyBytes));
      if (data is! Map<String, dynamic>) return null;

      final uid = data['uid']?.toString() ?? data['id']?.toString() ?? '';
      final isPro = data['prostatus']?.toString().toLowerCase() == 'pro';
      final name = _buildName(data);
      if (uid.isEmpty && name == 'JioSaavn User') {
        return null;
      }

      return ServiceProfile(
        id: uid.isEmpty ? 'saavn_user' : uid,
        displayName: name,
        subtitle: isPro ? 'JioSaavn Pro' : 'JioSaavn Account',
        imageUrl: data['image']?.toString() ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  static String _buildName(Map<String, dynamic> data) {
    final first = data['firstname']?.toString().trim() ?? '';
    final last = data['lastname']?.toString().trim() ?? '';
    final full = '$first $last'.trim();
    if (full.isNotEmpty) return full;
    final username = data['username']?.toString().trim() ?? '';
    if (username.isNotEmpty) return username;
    return 'JioSaavn User';
  }

  /// Syncs the user's JioSaavn playlists.
  static Future<List<Playlist>> fetchUserPlaylists(
    String cookieHeader, {
    String quality = '320',
  }) async {
    final playlists = <Playlist>[];
    try {
      final uri = Uri.parse(
        '$_apiBase?__call=user.getUserPlaylists&_format=json&_marker=0&api_version=4&ctx=web6dot0',
      );
      final res = await http
          .get(uri, headers: _headers(cookieHeader))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return playlists;

      final data = json.decode(utf8.decode(res.bodyBytes));
      final rawList = data is List
          ? data
          : (data is Map ? (data['list'] as List<dynamic>? ?? []) : <dynamic>[]);

      for (final item in rawList.whereType<Map<String, dynamic>>()) {
        final id = item['listid']?.toString() ?? item['id']?.toString() ?? '';
        if (id.isEmpty) continue;
        final title = SaavnService.unescapeHtml(
          item['listname']?.toString() ?? item['title']?.toString() ?? 'JioSaavn Playlist',
        );
        final permaUrl = item['perma_url']?.toString() ?? '';
        String cover = (item['image']?.toString() ?? '')
            .replaceAll('150x150.jpg', '500x500.jpg');
        if (cover.startsWith('http://')) {
          cover = cover.replaceFirst('http://', 'https://');
        }

        List<Song> tracks = [];
        if (permaUrl.isNotEmpty) {
          final loaded = await SaavnService.fetchPlaylistOrAlbum(
            permaUrl,
            quality: quality,
          );
          if (loaded != null) {
            tracks = loaded.tracks;
            if (cover.isEmpty) cover = loaded.cover;
          }
        } else {
          tracks = await _fetchPlaylistDetailsById(cookieHeader, id, quality: quality);
        }

        if (tracks.isNotEmpty) {
          playlists.add(Playlist(
            id: 'saavn_$id',
            name: title,
            cover: cover,
            tracks: Song.deduplicate(tracks),
          ));
        }
      }
    } catch (_) {}
    return playlists;
  }

  static Future<List<Song>> _fetchPlaylistDetailsById(
    String cookieHeader,
    String listId, {
    String quality = '320',
  }) async {
    try {
      final uri = Uri.parse(
        '$_apiBase?__call=playlist.getDetails&_format=json&_marker=0&api_version=4&ctx=web6dot0&listid=$listId',
      );
      final res = await http
          .get(uri, headers: _headers(cookieHeader))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return [];
      final data = json.decode(utf8.decode(res.bodyBytes));
      if (data is! Map<String, dynamic>) return [];
      final list = data['list'] as List<dynamic>? ?? [];
      return _parseSongs(list, quality: quality);
    } catch (_) {
      return [];
    }
  }

  /// Fetches the user's liked/saved songs from JioSaavn.
  static Future<List<Song>> fetchLikedSongs(
    String cookieHeader, {
    String quality = '320',
  }) async {
    try {
      final uri = Uri.parse(
        '$_apiBase?__call=library.getAll&_format=json&_marker=0&api_version=4&ctx=web6dot0',
      );
      final res = await http
          .get(uri, headers: _headers(cookieHeader))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return [];
      final data = json.decode(utf8.decode(res.bodyBytes));
      if (data is! Map<String, dynamic>) return [];
      final rawSongs = data['songs'] as List<dynamic>? ?? [];
      final songIds = rawSongs
          .map((e) => e is Map ? e['id']?.toString() : e?.toString())
          .whereType<String>()
          .where((id) => id.isNotEmpty)
          .take(50)
          .toList();
      if (songIds.isEmpty) return [];

      final detailsUri = Uri.parse(
        '$_apiBase?__call=song.getDetails&_format=json&_marker=0&api_version=4&ctx=web6dot0&pids=${songIds.join(',')}',
      );
      final detailsRes = await http
          .get(detailsUri, headers: _headers(cookieHeader))
          .timeout(const Duration(seconds: 12));
      if (detailsRes.statusCode != 200) return [];
      final detailsData = json.decode(utf8.decode(detailsRes.bodyBytes));
      if (detailsData is Map<String, dynamic>) {
        final songsList = detailsData['songs'] as List<dynamic>? ??
            detailsData.values.whereType<Map<String, dynamic>>().toList();
        return _parseSongs(songsList, quality: quality);
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  static List<Song> _parseSongs(List<dynamic> list, {String quality = '320'}) {
    final songs = <Song>[];
    for (final item in list.whereType<Map<String, dynamic>>()) {
      final moreInfo = item['more_info'] as Map<String, dynamic>? ?? {};
      final enc = moreInfo['encrypted_media_url']?.toString();
      final streamUrl = SaavnService.decryptMediaUrl(enc, quality: quality);
      String img = (item['image']?.toString() ?? '')
          .replaceAll('150x150.jpg', '500x500.jpg');
      if (img.startsWith('http://')) {
        img = img.replaceFirst('http://', 'https://');
      }
      final dur = int.tryParse(moreInfo['duration']?.toString() ?? '') ?? 0;
      songs.add(Song(
        id: item['id']?.toString() ?? '',
        title: SaavnService.unescapeHtml(item['title']?.toString() ?? 'Unknown Title'),
        artist: SaavnService.unescapeHtml(item['subtitle']?.toString() ?? 'Unknown Artist'),
        album: SaavnService.unescapeHtml(moreInfo['album']?.toString() ?? ''),
        duration: dur,
        image: img,
        streamUrl: streamUrl,
      ));
    }
    return Song.deduplicate(songs);
  }
}
