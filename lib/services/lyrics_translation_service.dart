import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/lyric_line.dart';

class LyricsTranslationService {
  // In-memory cache: "songId_langCode" -> List<LyricLine>
  static final Map<String, List<LyricLine>> _cache = {};

  static const Map<String, String> supportedLanguages = {
    'original': 'Original (As Released)',
    'roman': 'Roman / English Script (Sing-along)',
    'en_meaning': 'English Meaning (Translation)',
    'hi': 'Hindi (हिंदी)',
    'pa': 'Punjabi (ਪੰਜਾਬੀ)',
    'gu': 'Gujarati (ગુજરાતી)',
    'bn': 'Bengali (বাংলা)',
    'mr': 'Marathi (मराठी)',
    'ta': 'Tamil (தமிழ்)',
    'te': 'Telugu (తెలుగు)',
  };

  /// Transforms lyrics into the requested language or script
  static Future<List<LyricLine>> transform({
    required String songId,
    required List<LyricLine> lines,
    required String targetLang,
  }) async {
    if (lines.isEmpty || targetLang == 'original') {
      return lines;
    }

    final cacheKey = '${songId}_$targetLang';
    if (_cache.containsKey(cacheKey)) {
      return _cache[cacheKey]!;
    }

    try {
      List<String> transformedTexts = [];

      if (targetLang == 'en_meaning') {
        transformedTexts = await _translateToEnglish(lines.map((l) => l.text).toList());
      } else if (targetLang == 'roman') {
        transformedTexts = await _transliterateToRoman(lines.map((l) => l.text).toList());
      } else {
        transformedTexts = await _transliterateToScript(lines.map((l) => l.text).toList(), targetLang);
      }

      if (transformedTexts.length == lines.length) {
        final List<LyricLine> newLines = [];
        for (int i = 0; i < lines.length; i++) {
          newLines.add(LyricLine(
            time: lines[i].time,
            text: transformedTexts[i].trim().isEmpty ? lines[i].text : transformedTexts[i],
          ));
        }
        _cache[cacheKey] = newLines;
        return newLines;
      }
    } catch (_) {}

    return lines;
  }

  /// Translates lyrics to English Meaning
  static Future<List<String>> _translateToEnglish(List<String> texts) async {
    final joined = texts.join('\n');
    final enc = Uri.encodeComponent(joined);
    final url = Uri.parse('https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=en&dt=t&q=$enc');

    final res = await http.get(url, headers: {
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
    }).timeout(const Duration(seconds: 7));

    if (res.statusCode == 200) {
      final data = json.decode(utf8.decode(res.bodyBytes));
      final segments = data[0] as List<dynamic>?;
      if (segments != null) {
        final fullTranslated = segments.map((s) => s[0]?.toString() ?? '').join('');
        final lines = fullTranslated.split('\n');
        if (lines.length == texts.length) return lines;
      }
    }
    return texts;
  }

  /// Transliterates native Indic/Arabic/CJK scripts to Roman / Latin alphabet (Hinglish/Romaji)
  static Future<List<String>> _transliterateToRoman(List<String> texts) async {
    final joined = texts.join('\n');
    final enc = Uri.encodeComponent(joined);
    final url = Uri.parse('https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=en&dt=rm&q=$enc');

    final res = await http.get(url, headers: {
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
    }).timeout(const Duration(seconds: 7));

    if (res.statusCode == 200) {
      final data = json.decode(utf8.decode(res.bodyBytes));
      final segments = data[0] as List<dynamic>?;
      if (segments != null) {
        final List<String> romanParts = [];
        for (final s in segments) {
          if (s is List && s.length > 3 && s[3] != null) {
            romanParts.add(s[3].toString());
          }
        }
        if (romanParts.isNotEmpty) {
          final fullRoman = romanParts.join('\n');
          final lines = fullRoman.split('\n');
          if (lines.length == texts.length) return lines;
        }
      }
    }
    return texts;
  }

  /// Transliterates Roman/Latin text to Indic scripts (Hindi, Punjabi, Bengali, Gujarati, etc.)
  static Future<List<String>> _transliterateToScript(List<String> texts, String lang) async {
    final itc = '$lang-t-i0-und';
    final joined = texts.join('\n');
    final enc = Uri.encodeComponent(joined);
    final url = Uri.parse('https://inputtools.google.com/request?text=$enc&itc=$itc&num=1&cp=0&cs=1&ie=utf-8&oe=utf-8');

    final res = await http.get(url).timeout(const Duration(seconds: 7));

    if (res.statusCode == 200) {
      final data = json.decode(utf8.decode(res.bodyBytes));
      if (data is List && data.length > 1 && data[0] == 'SUCCESS') {
        final responses = data[1] as List<dynamic>?;
        if (responses != null && responses.isNotEmpty) {
          final first = responses[0] as List<dynamic>?;
          if (first != null && first.length > 1) {
            final candidates = first[1] as List<dynamic>?;
            if (candidates != null && candidates.isNotEmpty) {
              final resultStr = candidates[0].toString();
              final lines = resultStr.split('\n');
              if (lines.length == texts.length) return lines;
            }
          }
        }
      }
    }
    return texts;
  }
}
