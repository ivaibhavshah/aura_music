import 'dart:convert';
import 'dart:io';
import '../models/playlist.dart';
import '../models/song.dart';

sealed class AuraLinkResult {}

class AuraSongLink extends AuraLinkResult {
  final Song song;
  AuraSongLink(this.song);
}

class AuraPlaylistLink extends AuraLinkResult {
  final Playlist playlist;
  AuraPlaylistLink(this.playlist);
}

class AuraLinkService {
  static const String scheme = 'auramusic';

  static final RegExp _linkRegex = RegExp(
    r'auramusic://(?:song|playlist)\?[^\s]+',
    caseSensitive: false,
  );

  /// Builds a shareable `auramusic://song?...` URL for [song].
  static String buildSongUrl(Song song) {
    final params = <String, String>{
      if (song.id.isNotEmpty) 'id': song.id,
      'title': song.title,
      'artist': song.artist,
      if (song.album.isNotEmpty) 'album': song.album,
      if (song.duration > 0) 'dur': song.duration.toString(),
      if (song.image.isNotEmpty) 'img': song.image,
    };
    return Uri(scheme: scheme, host: 'song', queryParameters: params).toString();
  }

  /// Builds a shareable `auramusic://playlist?d=...` URL for [playlist].
  static String buildPlaylistUrl(Playlist playlist) {
    final payload = <String, dynamic>{
      'n': playlist.name,
      if (playlist.cover.isNotEmpty) 'c': playlist.cover,
      't': playlist.tracks
          .map((s) => <String, dynamic>{
                if (s.id.isNotEmpty) 'i': s.id,
                't': s.title,
                'a': s.artist,
                if (s.album.isNotEmpty) 'l': s.album,
                if (s.duration > 0) 'd': s.duration,
                if (s.image.isNotEmpty) 'm': s.image,
              })
          .toList(),
    };
    final jsonBytes = utf8.encode(json.encode(payload));
    final compressed = zlib.encode(jsonBytes);
    final encoded = base64UrlEncode(compressed).replaceAll('=', '');
    return Uri(
      scheme: scheme,
      host: 'playlist',
      queryParameters: {'d': encoded},
    ).toString();
  }

  /// Formats the share text for a song.
  static String formatSongShareText(Song song) {
    return '🎵 Listen to "${song.title}" by ${song.artist} on Aura Music!\n${buildSongUrl(song)}';
  }

  /// Formats the share text for a playlist.
  static String formatPlaylistShareText(Playlist playlist) {
    return '🎵 Aura Music Playlist: ${playlist.name} (${playlist.tracks.length} songs)\n${buildPlaylistUrl(playlist)}';
  }

  /// Extracts and parses an `auramusic://` URL from raw text or a URI string.
  static AuraLinkResult? parse(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    final match = _linkRegex.firstMatch(trimmed);
    final uriStr = match?.group(0) ?? trimmed;
    final uri = Uri.tryParse(uriStr);
    if (uri == null || uri.scheme.toLowerCase() != scheme) return null;

    switch (uri.host.toLowerCase()) {
      case 'song':
        return _parseSongUri(uri);
      case 'playlist':
        return _parsePlaylistUri(uri);
      default:
        return null;
    }
  }

  static AuraSongLink? _parseSongUri(Uri uri) {
    final q = uri.queryParameters;
    final title = (q['title'] ?? '').trim();
    if (title.isEmpty) return null;

    final artist = (q['artist'] ?? 'Unknown Artist').trim();
    final id = (q['id'] ?? 'shared_${title.hashCode}').trim();
    final album = (q['album'] ?? '').trim();
    final duration = int.tryParse(q['dur'] ?? '') ?? 0;
    final image = (q['img'] ?? '').trim();

    return AuraSongLink(
      Song(
        id: id,
        title: title,
        artist: artist.isEmpty ? 'Unknown Artist' : artist,
        album: album,
        duration: duration,
        image: image,
      ),
    );
  }

  static AuraPlaylistLink? _parsePlaylistUri(Uri uri) {
    final encoded = uri.queryParameters['d'];
    if (encoded == null || encoded.isEmpty) return null;

    try {
      final padLen = (4 - encoded.length % 4) % 4;
      final normalized = encoded + ('=' * padLen);
      final compressed = base64Url.decode(normalized);
      final jsonStr = utf8.decode(zlib.decode(compressed));
      final data = json.decode(jsonStr) as Map<String, dynamic>;

      final name = (data['n'] as String? ?? 'Shared Playlist').trim();
      final cover = (data['c'] as String? ?? '').trim();
      final rawTracks = data['t'] as List<dynamic>? ?? [];

      final tracks = <Song>[];
      for (int i = 0; i < rawTracks.length; i++) {
        final item = rawTracks[i] as Map<String, dynamic>;
        final title = (item['t'] as String? ?? '').trim();
        if (title.isEmpty) continue;
        tracks.add(Song(
          id: (item['i'] as String? ?? 'shared_${i}_${title.hashCode}').trim(),
          title: title,
          artist: (item['a'] as String? ?? 'Unknown Artist').trim(),
          album: (item['l'] as String? ?? '').trim(),
          duration: (item['d'] as num?)?.toInt() ?? 0,
          image: (item['m'] as String? ?? '').trim(),
        ));
      }

      if (tracks.isEmpty) return null;

      return AuraPlaylistLink(
        Playlist(
          id: 'aura_${DateTime.now().millisecondsSinceEpoch}',
          name: name.isEmpty ? 'Shared Playlist' : name,
          cover: cover.isNotEmpty ? cover : tracks.first.image,
          tracks: Song.deduplicate(tracks),
        ),
      );
    } catch (_) {
      return null;
    }
  }
}
