import 'dart:convert';
import 'package:dart_des/dart_des.dart';
import 'package:http/http.dart' as http;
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
      return songs;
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
}
