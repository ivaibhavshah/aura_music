import 'song.dart';

class Playlist {
  final String id;
  final String name;
  final String cover;
  final List<Song> tracks;
  final bool isSpotify;

  Playlist({
    required this.id,
    required this.name,
    this.cover = '',
    required this.tracks,
    this.isSpotify = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'cover': cover,
    'tracks': tracks.map((t) => t.toJson()).toList(),
    'isSpotify': isSpotify,
  };

  factory Playlist.fromJson(Map<String, dynamic> json) => Playlist(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? 'Untitled Playlist',
    cover: json['cover'] as String? ?? '',
    tracks: (json['tracks'] as List<dynamic>? ?? [])
        .map((t) => Song.fromJson(t as Map<String, dynamic>))
        .toList(),
    isSpotify: json['isSpotify'] as bool? ?? false,
  );
}
