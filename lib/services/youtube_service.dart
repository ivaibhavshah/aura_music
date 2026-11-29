import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/playlist.dart';
import '../models/song.dart';

class YouTubeService {
  /// Extracts playlist ID from various YouTube and YouTube Music URL formats
  static String? extractPlaylistId(String urlOrId) {
    final input = urlOrId.trim();
    if (RegExp(r'^[a-zA-Z0-9_-]{10,}$').hasMatch(input)) {
      return input;
    }
    final uri = Uri.tryParse(input);
    if (uri != null) {
      final listParam = uri.queryParameters['list'];
      if (listParam != null && listParam.isNotEmpty) {
        return listParam;
      }
    }
    final match = RegExp(r'[?&]list=([a-zA-Z0-9_-]+)').firstMatch(input);
    return match?.group(1);
  }

  /// Cleans video title by removing '(Official Music Video)', '[Audio]', etc.
  static String cleanTitle(String rawTitle) {
    return rawTitle
        .replaceAll(RegExp(r'\s*[\(\[](Official\s*)?(Music\s*)?(Video|Audio|Lyric Video|Lyrics|Visualizer)[\)\]]', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*[\(\[](HD|4K|Remastered)[\)\]]', caseSensitive: false), '')
        .trim();
  }

  /// Fetches playlist tracks from YouTube Innertube API
  static Future<Playlist?> fetchPlaylist(String urlOrId) async {
    final playlistId = extractPlaylistId(urlOrId);
    if (playlistId == null || playlistId.isEmpty) {
      debugPrint('YouTubeService: Invalid playlist ID');
      return null;
    }

    final browseId = playlistId.startsWith('VL') ? playlistId : 'VL$playlistId';
    final innertubeUrl = 'https://www.youtube.com/youtubei/v1/browse?prettyPrint=false';

    try {
      final response = await http.post(
        Uri.parse(innertubeUrl),
        headers: {
          'Content-Type': 'application/json',
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36',
        },
        body: json.encode({
          'context': {
            'client': {
              'clientName': 'WEB',
              'clientVersion': '2.20230622.06.00',
              'hl': 'en',
              'gl': 'US',
            }
          },
          'browseId': browseId,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return null;

      final data = json.decode(utf8.decode(response.bodyBytes));
      final contents = data['contents'];
      if (contents == null) return null;

      // Extract playlist metadata
      String playlistTitle = 'YouTube Mix';
      String cover = '';

      final microformat = data['microformat']?['microformatDataRenderer'];
      if (microformat != null && microformat['title'] != null) {
        playlistTitle = microformat['title'].toString();
      }

      final twoColumn = contents['twoColumnBrowseResultsRenderer'];
      final tabs = twoColumn?['tabs'] as List<dynamic>?;
      if (tabs == null || tabs.isEmpty) return null;

      final tab0 = tabs[0]['tabRenderer'];
      final sectionList = tab0?['content']?['sectionListRenderer']?['contents'] as List<dynamic>?;
      if (sectionList == null) return null;

      final List<Song> tracks = [];

      for (final section in sectionList) {
        final itemSection = section['itemSectionRenderer'];
        final itemContents = itemSection?['contents'] as List<dynamic>?;
        if (itemContents == null) continue;

        for (final item in itemContents) {
          // Format A: Modern lockupViewModel
          final lockup = item['lockupViewModel'];
          if (lockup != null) {
            final contentId = lockup['contentId']?.toString() ?? 'yt_${tracks.length}';
            final accessibility = lockup['rendererContext']?['accessibilityContext']?['label']?.toString();
            final imageSources = lockup['contentImage']?['thumbnailViewModel']?['image']?['sources'] as List<dynamic>?;
            final thumb = (imageSources != null && imageSources.isNotEmpty)
                ? imageSources.last['url']?.toString() ?? ''
                : 'https://i.ytimg.com/vi/$contentId/hqdefault.jpg';

            if (cover.isEmpty && thumb.isNotEmpty) {
              cover = thumb;
            }

            String title = '';
            String artist = 'YouTube';

            if (accessibility != null && accessibility.isNotEmpty) {
              // accessibility label usually is "Title - Artist X minutes, Y seconds"
              var cleanLabel = accessibility.replaceAll(RegExp(r'\s*\d+\s*(minutes?|seconds?|hours?).*$', caseSensitive: false), '').trim();
              if (cleanLabel.contains(' - ')) {
                final parts = cleanLabel.split(' - ');
                title = cleanTitle(parts[0]);
                artist = parts.sublist(1).join(' - ').trim();
              } else {
                title = cleanTitle(cleanLabel);
              }
            } else {
              title = 'Track ${tracks.length + 1}';
            }

            tracks.add(Song(
              id: contentId,
              title: title.isNotEmpty ? title : 'Track ${tracks.length + 1}',
              artist: artist.isNotEmpty ? artist : 'Various Artists',
              album: playlistTitle,
              image: thumb,
            ));
          }

          // Format B: Legacy playlistVideoRenderer
          final pvr = item['playlistVideoRenderer'];
          if (pvr != null) {
            final videoId = pvr['videoId']?.toString() ?? 'yt_${tracks.length}';
            final titleRuns = pvr['title']?['runs'] as List<dynamic>?;
            final rawTitle = (titleRuns != null && titleRuns.isNotEmpty) ? titleRuns[0]['text']?.toString() ?? '' : '';
            final bylineRuns = pvr['shortBylineText']?['runs'] as List<dynamic>?;
            final author = (bylineRuns != null && bylineRuns.isNotEmpty) ? bylineRuns[0]['text']?.toString() ?? '' : 'YouTube';
            final thumb = 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

            if (cover.isEmpty) cover = thumb;

            var title = cleanTitle(rawTitle);
            var artist = author;
            if (title.contains(' - ')) {
              final parts = title.split(' - ');
              artist = parts[0].trim();
              title = parts.sublist(1).join(' - ').trim();
            }

            tracks.add(Song(
              id: videoId,
              title: title.isNotEmpty ? title : rawTitle,
              artist: artist.isNotEmpty ? artist : 'Various Artists',
              album: playlistTitle,
              image: thumb,
            ));
          }
        }
      }

      if (tracks.isEmpty) return null;

      return Playlist(
        id: 'yt_${DateTime.now().millisecondsSinceEpoch}',
        name: playlistTitle,
        cover: cover,
        tracks: Song.deduplicate(tracks),
      );
    } catch (e) {
      debugPrint('YouTube fetch playlist error: $e');
      return null;
    }
  }
}
