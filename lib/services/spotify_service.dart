import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/playlist.dart';
import '../models/song.dart';

class SpotifyService {
  /// Extracts the Spotify playlist or album ID from a link
  static String? extractId(String url) {
    final playlistMatch = RegExp(r'playlist[/:]([a-zA-Z0-9]+)').firstMatch(url);
    if (playlistMatch != null) return playlistMatch.group(1);

    final albumMatch = RegExp(r'album[/:]([a-zA-Z0-9]+)').firstMatch(url);
    if (albumMatch != null) return albumMatch.group(1);

    return null;
  }

  /// Parses a public Spotify playlist or album using the embed interface
  static Future<Playlist?> parsePlaylist(String url) async {
    final id = extractId(url);
    if (id == null) return null;

    final isAlbum = url.contains('album');
    final embedUrl = isAlbum
        ? 'https://open.spotify.com/embed/album/$id'
        : 'https://open.spotify.com/embed/playlist/$id';

    try {
      final response = await http.get(
        Uri.parse(embedUrl),
        headers: {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return null;

      final body = response.body;
      final scriptMatch = RegExp(r'<script id="__NEXT_DATA__" type="application/json">([^<]+)</script>').firstMatch(body);
      if (scriptMatch == null) return null;

      final jsonRaw = scriptMatch.group(1);
      if (jsonRaw == null) return null;

      final data = json.decode(jsonRaw) as Map<String, dynamic>;
      final entity = data['props']?['pageProps']?['state']?['data']?['entity'] as Map<String, dynamic>?;
      if (entity == null) return null;

      final playlistName = entity['name']?.toString() ?? 'Spotify Playlist';
      String cover = '';
      final coverSources = entity['coverArt']?['sources'] as List<dynamic>?;
      if (coverSources != null && coverSources.isNotEmpty) {
        cover = coverSources[0]['url']?.toString() ?? '';
      }

      final rawTracks = entity['trackList'] as List<dynamic>? ?? [];
      final List<Song> tracks = [];

      for (int i = 0; i < rawTracks.length; i++) {
        final t = rawTracks[i] as Map<String, dynamic>;
        String title = t['title']?.toString() ?? t['name']?.toString() ?? '';
        if (title.isEmpty && t['track'] != null) {
          title = t['track']['name']?.toString() ?? '';
        }

        String artist = t['subtitle']?.toString() ?? t['artist']?.toString() ?? '';
        if (artist.isEmpty && t['artists'] != null) {
          final artistsList = (t['artists'] as List<dynamic>?)
              ?.map((a) => a['name']?.toString() ?? '')
              .where((name) => name.isNotEmpty)
              .toList();
          artist = artistsList?.join(', ') ?? '';
        }

        bool isRestricted = false;
        if (title.trim().isEmpty) {
          title = 'Track #${i + 1} (Spotify Geo-Blocked)';
          artist = 'Restricted on Spotify • Tap to resolve';
          isRestricted = true;
        }

        int dur = 0;
        final d = t['duration'];
        if (d != null) {
          final parsed = num.tryParse(d.toString());
          if (parsed != null) {
            dur = (parsed / 1000).round();
          }
        }

        tracks.add(Song(
          id: 'sp_${id}_$i',
          title: title.trim(),
          artist: artist.trim().isEmpty ? 'Unknown Artist' : artist.trim(),
          album: playlistName,
          duration: dur,
          image: cover,
          isRestricted: isRestricted,
        ));
      }

      return Playlist(
        id: 'sp_$id',
        name: playlistName,
        cover: cover,
        tracks: Song.deduplicate(tracks),
        isSpotify: true,
      );
    } catch (e) {
      return null;
    }
  }

  /// Parses raw text lines (e.g. "Song Name - Artist Name" or "Song Name")
  static Playlist parseTextList(String text, {String name = 'Imported Song List'}) {
    final lines = text.split('\n');
    final List<Song> tracks = [];
    int idx = 1;

    for (var line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;

      // Check for formats like: "1. Song Name - Artist" or "Song Name - Artist"
      String clean = trimmed.replaceFirst(RegExp(r'^\d+[\.\)]\s*'), '');
      String title = clean;
      String artist = 'Various Artists';

      if (clean.contains(' - ')) {
        final parts = clean.split(' - ');
        title = parts[0].trim();
        artist = parts.sublist(1).join(' - ').trim();
      } else if (clean.contains(' by ')) {
        final parts = clean.split(' by ');
        title = parts[0].trim();
        artist = parts.sublist(1).join(' by ').trim();
      }

      tracks.add(Song(
        id: 'txt_${DateTime.now().millisecondsSinceEpoch}_$idx',
        title: title,
        artist: artist,
        album: name,
        image: '',
      ));
      idx++;
    }

    return Playlist(
      id: 'txt_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      cover: '',
      tracks: Song.deduplicate(tracks),
      isSpotify: false,
    );
  }
}
