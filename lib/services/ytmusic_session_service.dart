import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../models/playlist.dart';
import '../models/song.dart';
import 'saavn_session_service.dart';
import 'youtube_service.dart';

/// Dial/BitChord-style YouTube Music session client using cookies from
/// `music.youtube.com` (`SAPISID` / `__Secure-3PAPISID`) and InnerTube `SAPISIDHASH`.
class YtMusicSessionService {
  static const String _origin = 'https://music.youtube.com';
  static const String _browseUrl = '$_origin/youtubei/v1/browse?prettyPrint=false';
  static const String _userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

  /// Extracts `SAPISID` or `__Secure-3PAPISID` from a Cookie header.
  static String? extractSapisid(String rawCookies) {
    final trimmed = rawCookies.trim();
    if (trimmed.isEmpty) return null;
    final m1 = RegExp(r'(?:^|;\s*)__Secure-3PAPISID=([^;\s]+)').firstMatch(trimmed);
    if (m1 != null && m1.group(1)!.isNotEmpty) return m1.group(1)!.trim();
    final m2 = RegExp(r'(?:^|;\s*)SAPISID=([^;\s]+)').firstMatch(trimmed);
    if (m2 != null && m2.group(1)!.isNotEmpty) return m2.group(1)!.trim();
    return null;
  }

  static bool hasSessionCookie(String rawCookies) => extractSapisid(rawCookies) != null;

  /// Builds the `SAPISIDHASH` Authorization header required by authenticated InnerTube calls.
  static String buildSapisidHash(String sapisid, {int? timestampSeconds}) {
    final ts = timestampSeconds ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);
    final payload = '$ts $sapisid $_origin';
    final digest = sha1Hex(utf8.encode(payload));
    return 'SAPISIDHASH ${ts}_$digest';
  }

  static Map<String, String> _headers(String cookieHeader) {
    final sapisid = extractSapisid(cookieHeader) ?? '';
    return {
      'Cookie': cookieHeader,
      'Authorization': buildSapisidHash(sapisid),
      'Origin': _origin,
      'Referer': '$_origin/',
      'X-Origin': _origin,
      'Content-Type': 'application/json',
      'User-Agent': _userAgent,
    };
  }

  static Map<String, dynamic> _context() => {
        'client': {
          'clientName': 'WEB_REMIX',
          'clientVersion': '1.20241201.01.00',
          'hl': 'en',
          'gl': 'IN',
        },
      };

  /// Verifies the YouTube Music session by calling InnerTube `account/account_menu`.
  static Future<ServiceProfile?> fetchProfile(String cookieHeader) async {
    if (!hasSessionCookie(cookieHeader)) return null;
    try {
      final res = await http
          .post(
            Uri.parse('$_origin/youtubei/v1/account/account_menu?prettyPrint=false'),
            headers: _headers(cookieHeader),
            body: json.encode({'context': _context()}),
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;

      final data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final header = data['actions']?[0]?['openPopupAction']?['popup']
          ?['multiPageMenuRenderer']?['header']?['activeAccountHeaderRenderer'];
      if (header is Map<String, dynamic>) {
        final name = header['accountName']?['runs']?[0]?['text']?.toString() ??
            'YouTube Music User';
        final handle = header['channelHandle']?['runs']?[0]?['text']?.toString() ??
            'YouTube Music Account';
        final thumbs = header['accountPhoto']?['thumbnails'] as List<dynamic>?;
        final avatar = (thumbs != null && thumbs.isNotEmpty && thumbs.last is Map)
            ? (thumbs.last['url']?.toString() ?? '')
            : '';
        return ServiceProfile(
          id: name.toLowerCase().replaceAll(' ', '_'),
          displayName: name,
          subtitle: handle,
          imageUrl: avatar,
        );
      }

      // If cookies were accepted by InnerTube with HTTP 200, allow signed-in state.
      return const ServiceProfile(
        id: 'ytmusic_user',
        displayName: 'YouTube Music User',
        subtitle: 'Signed in with Google',
      );
    } catch (_) {
      return null;
    }
  }

  /// Syncs the user's YouTube Music playlists via `FEmusic_liked_playlists`.
  static Future<List<Playlist>> fetchUserPlaylists(String cookieHeader) async {
    final result = <Playlist>[];
    if (!hasSessionCookie(cookieHeader)) return result;
    try {
      final res = await http
          .post(
            Uri.parse(_browseUrl),
            headers: _headers(cookieHeader),
            body: json.encode({
              'context': _context(),
              'browseId': 'FEmusic_liked_playlists',
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return result;
      final data = json.decode(utf8.decode(res.bodyBytes));
      final items = _findTwoRowItems(data);

      for (final item in items.take(15)) {
        final title = item['title']?['runs']?[0]?['text']?.toString() ?? '';
        final browseId = item['navigationEndpoint']?['browseEndpoint']?['browseId']?.toString() ?? '';
        if (title.isEmpty || browseId.isEmpty) continue;
        final thumbs = item['thumbnailRenderer']?['musicThumbnailRenderer']
            ?['thumbnail']?['thumbnails'] as List<dynamic>?;
        final cover = (thumbs != null && thumbs.isNotEmpty && thumbs.last is Map)
            ? (thumbs.last['url']?.toString() ?? '')
            : '';

        final cleanId = browseId.startsWith('VL') ? browseId.substring(2) : browseId;
        final loaded = await YouTubeService.fetchPlaylist(cleanId);
        if (loaded != null && loaded.tracks.isNotEmpty) {
          result.add(Playlist(
            id: 'ytm_$cleanId',
            name: title,
            cover: cover.isNotEmpty ? cover : loaded.cover,
            tracks: loaded.tracks,
          ));
        }
      }
    } catch (_) {}
    return result;
  }

  /// Syncs the user's Liked Music (`FEmusic_liked_videos`).
  static Future<List<Song>> fetchLikedSongs(String cookieHeader) async {
    if (!hasSessionCookie(cookieHeader)) return [];
    try {
      final res = await http
          .post(
            Uri.parse(_browseUrl),
            headers: _headers(cookieHeader),
            body: json.encode({
              'context': _context(),
              'browseId': 'FEmusic_liked_videos',
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return [];
      final data = json.decode(utf8.decode(res.bodyBytes));
      return Song.deduplicate(_findResponsiveSongs(data));
    } catch (_) {
      return [];
    }
  }

  static List<Map<String, dynamic>> _findTwoRowItems(dynamic node) {
    final out = <Map<String, dynamic>>[];
    void walk(dynamic n) {
      if (n is Map<String, dynamic>) {
        if (n['musicTwoRowItemRenderer'] is Map<String, dynamic>) {
          out.add(n['musicTwoRowItemRenderer'] as Map<String, dynamic>);
        }
        for (final v in n.values) {
          walk(v);
        }
      } else if (n is List) {
        for (final item in n) {
          walk(item);
        }
      }
    }
    walk(node);
    return out;
  }

  static List<Song> _findResponsiveSongs(dynamic node) {
    final out = <Song>[];
    void walk(dynamic n) {
      if (n is Map<String, dynamic>) {
        final r = n['musicResponsiveListItemRenderer'];
        if (r is Map<String, dynamic>) {
          final flex = r['flexColumns'] as List<dynamic>? ?? [];
          String title = '';
          String artist = '';
          if (flex.isNotEmpty) {
            final runs = flex[0]?['musicResponsiveListItemFlexColumnRenderer']
                ?['text']?['runs'] as List<dynamic>?;
            if (runs != null && runs.isNotEmpty) {
              title = runs[0]?['text']?.toString() ?? '';
            }
          }
          if (flex.length > 1) {
            final runs = flex[1]?['musicResponsiveListItemFlexColumnRenderer']
                ?['text']?['runs'] as List<dynamic>?;
            if (runs != null && runs.isNotEmpty) {
              artist = runs[0]?['text']?.toString() ?? '';
            }
          }
          final videoId = r['playlistItemData']?['videoId']?.toString() ??
              r['overlay']?['musicItemThumbnailOverlayRenderer']?['content']
                  ?['musicPlayButtonRenderer']?['playNavigationEndpoint']
                  ?['watchEndpoint']?['videoId']
                  ?.toString() ??
              '';
          final thumbs = r['thumbnail']?['musicThumbnailRenderer']
              ?['thumbnail']?['thumbnails'] as List<dynamic>?;
          final cover = (thumbs != null && thumbs.isNotEmpty && thumbs.last is Map)
              ? (thumbs.last['url']?.toString() ?? '')
              : '';
          if (title.isNotEmpty && videoId.isNotEmpty) {
            out.add(Song(
              id: 'ytm_$videoId',
              title: YouTubeService.cleanTitle(title),
              artist: artist.isEmpty ? 'YouTube Music' : artist,
              album: 'YT Music Liked',
              image: cover,
            ));
          }
        }
        for (final v in n.values) {
          walk(v);
        }
      } else if (n is List) {
        for (final item in n) {
          walk(item);
        }
      }
    }
    walk(node);
    return out;
  }

  // ==================== PURE-DART SHA-1 (FIPS 180-4) ====================

  static int _rotl(int x, int n) =>
      ((x << n) | ((x & 0xffffffff) >>> (32 - n))) & 0xffffffff;

  static String sha1Hex(List<int> input) {
    final bitLen = input.length * 8;
    final bytes = List<int>.from(input)..add(0x80);
    while ((bytes.length % 64) != 56) {
      bytes.add(0);
    }
    for (var i = 7; i >= 0; i--) {
      bytes.add((bitLen >> (i * 8)) & 0xff);
    }

    var h0 = 0x67452301;
    var h1 = 0xEFCDAB89;
    var h2 = 0x98BADCFE;
    var h3 = 0x10325476;
    var h4 = 0xC3D2E1F0;
    final w = List<int>.filled(80, 0);

    for (var offset = 0; offset < bytes.length; offset += 64) {
      for (var i = 0; i < 16; i++) {
        final j = offset + i * 4;
        w[i] = (bytes[j] << 24) |
            (bytes[j + 1] << 16) |
            (bytes[j + 2] << 8) |
            bytes[j + 3];
      }
      for (var i = 16; i < 80; i++) {
        w[i] = _rotl(w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16], 1);
      }

      var a = h0;
      var b = h1;
      var c = h2;
      var d = h3;
      var e = h4;

      for (var i = 0; i < 80; i++) {
        int f, k;
        if (i < 20) {
          f = (b & c) | ((~b & 0xffffffff) & d);
          k = 0x5A827999;
        } else if (i < 40) {
          f = b ^ c ^ d;
          k = 0x6ED9EBA1;
        } else if (i < 60) {
          f = (b & c) | (b & d) | (c & d);
          k = 0x8F1BBCDC;
        } else {
          f = b ^ c ^ d;
          k = 0xCA62C1D6;
        }
        final temp = (_rotl(a, 5) + f + e + k + w[i]) & 0xffffffff;
        e = d;
        d = c;
        c = _rotl(b, 30);
        b = a;
        a = temp;
      }

      h0 = (h0 + a) & 0xffffffff;
      h1 = (h1 + b) & 0xffffffff;
      h2 = (h2 + c) & 0xffffffff;
      h3 = (h3 + d) & 0xffffffff;
      h4 = (h4 + e) & 0xffffffff;
    }

    final out = Uint8List(20);
    final words = [h0, h1, h2, h3, h4];
    for (var i = 0; i < 5; i++) {
      out[i * 4] = (words[i] >> 24) & 0xff;
      out[i * 4 + 1] = (words[i] >> 16) & 0xff;
      out[i * 4 + 2] = (words[i] >> 8) & 0xff;
      out[i * 4 + 3] = words[i] & 0xff;
    }
    return out.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}
