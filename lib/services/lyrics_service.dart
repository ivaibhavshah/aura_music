import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/lyric_line.dart';

class LyricsService {
  /// Fetches lyrics from LRCLIB with smart fallback and UTF-8 decoding
  static Future<SongLyrics> getLyrics(String track, String artist) async {
    try {
      final cleanTrack = track.replaceAll(RegExp(r'\s*\(.*?\)'), '').trim();
      var cleanArtist = artist.split(RegExp(r'[,&-]|ft\.|feat\.'))[0].trim();
      // KR$NA -> KRSNA for LRCLIB search
      cleanArtist = cleanArtist.replaceAll(r'$', 'S');

      final encTrack = Uri.encodeComponent(cleanTrack);
      final encArtist = Uri.encodeComponent(cleanArtist);

      final url = Uri.parse('https://lrclib.net/api/get?track_name=$encTrack&artist_name=$encArtist');
      final res = await http.get(url, headers: {
        'User-Agent': 'AuraMusic/1.0 (Flutter; Android)',
      }).timeout(const Duration(seconds: 6));

      Map<String, dynamic>? data;
      if (res.statusCode == 200) {
        data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      }

      // If exact get failed or returned empty lyrics, perform a search query
      if (data == null ||
          ((data['plainLyrics'] == null || data['plainLyrics'].toString().trim().isEmpty) &&
              (data['syncedLyrics'] == null || data['syncedLyrics'].toString().trim().isEmpty))) {
        final searchQ = Uri.encodeComponent('$cleanTrack $cleanArtist');
        final searchUrl = Uri.parse('https://lrclib.net/api/search?q=$searchQ');
        final searchRes = await http.get(searchUrl, headers: {
          'User-Agent': 'AuraMusic/1.0 (Flutter; Android)',
        }).timeout(const Duration(seconds: 6));

        if (searchRes.statusCode == 200) {
          final searchList = json.decode(utf8.decode(searchRes.bodyBytes)) as List<dynamic>;
          if (searchList.isNotEmpty) {
            data = searchList.first as Map<String, dynamic>;
          }
        }
      }

      if (data == null) {
        return SongLyrics.empty();
      }

      final syncedRaw = data['syncedLyrics']?.toString();
      final plainRaw = data['plainLyrics']?.toString();

      List<LyricLine> syncedLines = [];
      if (syncedRaw != null && syncedRaw.isNotEmpty) {
        syncedLines = _parseLrc(syncedRaw);
      }

      return SongLyrics(
        trackName: data['trackName']?.toString() ?? track,
        artistName: data['artistName']?.toString() ?? artist,
        plainLyrics: plainRaw,
        syncedLines: syncedLines,
        hasSynced: syncedLines.isNotEmpty,
      );
    } catch (e) {
      return SongLyrics.empty();
    }
  }

  /// Parses standard LRC timestamps: [mm:ss.xx] Text
  static List<LyricLine> _parseLrc(String lrc) {
    final lines = lrc.split('\n');
    final List<LyricLine> result = [];
    final regExp = RegExp(r'\[(\d{2}):(\d{2})\.?(\d{2,3})?\](.*)');

    for (var line in lines) {
      final match = regExp.firstMatch(line.trim());
      if (match != null) {
        final minutes = int.tryParse(match.group(1) ?? '0') ?? 0;
        final seconds = int.tryParse(match.group(2) ?? '0') ?? 0;
        final msStr = match.group(3) ?? '0';
        int ms = int.tryParse(msStr) ?? 0;
        if (msStr.length == 2) ms *= 10;

        final duration = Duration(
          minutes: minutes,
          seconds: seconds,
          milliseconds: ms,
        );
        final text = match.group(4)?.trim() ?? '';
        result.add(LyricLine(time: duration, text: text));
      }
    }
    return result;
  }
}
