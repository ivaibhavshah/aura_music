import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/playlist.dart';
import '../models/song.dart';

class SpotifyAccountProfile {
  final String id;
  final String displayName;
  final String email;
  final String imageUrl;
  final String product;

  const SpotifyAccountProfile({
    required this.id,
    required this.displayName,
    this.email = '',
    this.imageUrl = '',
    this.product = 'free',
  });

  bool get isPremium => product.toLowerCase() == 'premium';

  Map<String, dynamic> toJson() => {
        'id': id,
        'displayName': displayName,
        'email': email,
        'imageUrl': imageUrl,
        'product': product,
      };

  factory SpotifyAccountProfile.fromJson(Map<String, dynamic> json) =>
      SpotifyAccountProfile(
        id: json['id']?.toString() ?? '',
        displayName: json['displayName']?.toString() ?? 'Spotify User',
        email: json['email']?.toString() ?? '',
        imageUrl: json['imageUrl']?.toString() ?? '',
        product: json['product']?.toString() ?? 'free',
      );

  factory SpotifyAccountProfile.fromSpotifyApi(Map<String, dynamic> json) {
    final images = json['images'] as List<dynamic>?;
    final avatar = (images != null && images.isNotEmpty && images.first is Map)
        ? (images.first['url']?.toString() ?? '')
        : '';
    return SpotifyAccountProfile(
      id: json['id']?.toString() ?? '',
      displayName: json['display_name']?.toString() ??
          json['id']?.toString() ??
          'Spotify User',
      email: json['email']?.toString() ?? '',
      imageUrl: avatar,
      product: json['product']?.toString() ?? 'free',
    );
  }
}

class SpotifySessionToken {
  final String accessToken;
  final int expiresAtMs;

  const SpotifySessionToken({
    required this.accessToken,
    required this.expiresAtMs,
  });

  bool get isExpired =>
      DateTime.now().millisecondsSinceEpoch >= (expiresAtMs - 60000);
}

/// Dial/BitChord-style Spotify session client using the user's own
/// `open.spotify.com` `sp_dc` cookie (no Developer Client ID required).
class SpotifySessionService {
  static const String _tokenEndpoint =
      'https://open.spotify.com/get_access_token?reason=transport&productType=web_player';
  static const String _apiBase = 'https://api.spotify.com/v1';
  static const String _userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

  /// Accepts either a raw `sp_dc` value or a full Cookie header containing `sp_dc=...`.
  static String? extractSpDcCookie(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    final match = RegExp(r'(?:^|;\s*)sp_dc=([^;\s]+)').firstMatch(trimmed);
    if (match != null && match.group(1) != null && match.group(1)!.isNotEmpty) {
      return match.group(1)!.trim();
    }

    // If the user pasted a different key=value cookie string without sp_dc, reject it.
    if (trimmed.contains('=') && !trimmed.startsWith('sp_dc=')) {
      return null;
    }

    final clean = trimmed.replaceAll('"', '').replaceAll("'", '').trim();
    if (clean.length < 16 || clean.contains(' ')) return null;
    return clean;
  }

  /// Exchanges an `sp_dc` session cookie for a short-lived Spotify web player token.
  static Future<SpotifySessionToken?> fetchAccessToken(String spDcCookie) async {
    try {
      final res = await http.get(
        Uri.parse(_tokenEndpoint),
        headers: {
          'Cookie': 'sp_dc=${spDcCookie.trim()}',
          'User-Agent': _userAgent,
          'Accept': 'application/json',
          'App-Platform': 'WebPlayer',
        },
      ).timeout(const Duration(seconds: 12));

      if (res.statusCode != 200) return null;
      final data = json.decode(res.body) as Map<String, dynamic>;
      final token = data['accessToken']?.toString() ?? '';
      if (token.isEmpty || data['isAnonymous'] == true) return null;

      final expiresMs = (data['accessTokenExpirationTimestampMs'] as num?)?.toInt() ??
          (DateTime.now().millisecondsSinceEpoch + 3600 * 1000);
      return SpotifySessionToken(accessToken: token, expiresAtMs: expiresMs);
    } catch (_) {
      return null;
    }
  }

  static Map<String, String> _authHeaders(String accessToken) => {
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
        'User-Agent': _userAgent,
      };

  static Future<SpotifyAccountProfile?> fetchProfile(String accessToken) async {
    try {
      final res = await http
          .get(Uri.parse('$_apiBase/me'), headers: _authHeaders(accessToken))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final data = json.decode(res.body) as Map<String, dynamic>;
      return SpotifyAccountProfile.fromSpotifyApi(data);
    } catch (_) {
      return null;
    }
  }

  static Future<List<Playlist>> fetchUserPlaylists(
    String accessToken, {
    int maxPlaylists = 20,
  }) async {
    final result = <Playlist>[];
    try {
      final res = await http
          .get(
            Uri.parse('$_apiBase/me/playlists?limit=$maxPlaylists'),
            headers: _authHeaders(accessToken),
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return result;
      final data = json.decode(res.body) as Map<String, dynamic>;
      final items = (data['items'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .toList();

      for (final item in items) {
        final id = item['id']?.toString() ?? '';
        if (id.isEmpty) continue;
        final name = item['name']?.toString() ?? 'Spotify Playlist';
        final images = item['images'] as List<dynamic>?;
        final cover = (images != null && images.isNotEmpty && images.first is Map)
            ? (images.first['url']?.toString() ?? '')
            : '';
        final tracks = await fetchPlaylistTracks(
          accessToken,
          id,
          playlistName: name,
          fallbackCover: cover,
        );
        if (tracks.isNotEmpty) {
          result.add(Playlist(
            id: 'sp_$id',
            name: name,
            cover: cover,
            tracks: Song.deduplicate(tracks),
            isSpotify: true,
          ));
        }
      }
    } catch (_) {}
    return result;
  }

  static Future<List<Song>> fetchPlaylistTracks(
    String accessToken,
    String playlistId, {
    String playlistName = 'Spotify Playlist',
    String fallbackCover = '',
    int limit = 100,
  }) async {
    final tracks = <Song>[];
    try {
      final res = await http
          .get(
            Uri.parse('$_apiBase/playlists/$playlistId/tracks?limit=$limit'),
            headers: _authHeaders(accessToken),
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return tracks;
      final data = json.decode(res.body) as Map<String, dynamic>;
      final items = data['items'] as List<dynamic>? ?? [];
      for (final raw in items) {
        if (raw is! Map<String, dynamic>) continue;
        final t = raw['track'];
        if (t is! Map<String, dynamic>) continue;
        final song = _trackToSong(
          t,
          fallbackAlbum: playlistName,
          fallbackCover: fallbackCover,
        );
        if (song != null) tracks.add(song);
      }
    } catch (_) {}
    return tracks;
  }

  static Future<List<Song>> fetchSavedTracks(
    String accessToken, {
    int limit = 50,
  }) async {
    final tracks = <Song>[];
    try {
      final res = await http
          .get(
            Uri.parse('$_apiBase/me/tracks?limit=$limit'),
            headers: _authHeaders(accessToken),
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return tracks;
      final data = json.decode(res.body) as Map<String, dynamic>;
      final items = data['items'] as List<dynamic>? ?? [];
      for (final raw in items) {
        if (raw is! Map<String, dynamic>) continue;
        final t = raw['track'];
        if (t is! Map<String, dynamic>) continue;
        final song = _trackToSong(t);
        if (song != null) tracks.add(song);
      }
    } catch (_) {}
    return Song.deduplicate(tracks);
  }

  static Song? _trackToSong(
    Map<String, dynamic> t, {
    String fallbackAlbum = '',
    String fallbackCover = '',
  }) {
    final title = t['name']?.toString().trim() ?? '';
    if (title.isEmpty) return null;
    final id = t['id']?.toString() ?? 'sp_${title.hashCode}';
    final artists = (t['artists'] as List<dynamic>?)
            ?.whereType<Map<String, dynamic>>()
            .map((a) => a['name']?.toString() ?? '')
            .where((n) => n.isNotEmpty)
            .join(', ') ??
        '';
    final album = t['album']?['name']?.toString() ?? fallbackAlbum;
    final images = t['album']?['images'] as List<dynamic>?;
    final cover = (images != null && images.isNotEmpty && images.first is Map)
        ? (images.first['url']?.toString() ?? fallbackCover)
        : fallbackCover;
    final durMs = (t['duration_ms'] as num?)?.toInt() ?? 0;

    return Song(
      id: 'sp_$id',
      title: title,
      artist: artists.isEmpty ? 'Unknown Artist' : artists,
      album: album,
      duration: (durMs / 1000).round(),
      image: cover,
    );
  }
}
