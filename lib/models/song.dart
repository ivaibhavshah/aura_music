class Song {
  final String id;
  final String title;
  final String artist;
  final String album;
  final int duration; // in seconds
  final String image;
  String? streamUrl;
  final bool isRestricted;
  final String? localFilePath;

  Song({
    required this.id,
    required this.title,
    required this.artist,
    this.album = '',
    this.duration = 0,
    required this.image,
    this.streamUrl,
    this.isRestricted = false,
    this.localFilePath,
  });

  bool get isDownloaded => localFilePath != null && localFilePath!.isNotEmpty;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'artist': artist,
    'album': album,
    'duration': duration,
    'image': image,
    'streamUrl': streamUrl,
    'isRestricted': isRestricted,
    'localFilePath': localFilePath,
  };

  factory Song.fromJson(Map<String, dynamic> json) => Song(
    id: json['id'] as String? ?? '',
    title: json['title'] as String? ?? 'Unknown Title',
    artist: json['artist'] as String? ?? 'Unknown Artist',
    album: json['album'] as String? ?? '',
    duration: (json['duration'] as num?)?.toInt() ?? 0,
    image: json['image'] as String? ?? '',
    streamUrl: json['streamUrl'] as String?,
    isRestricted: json['isRestricted'] as bool? ?? false,
    localFilePath: json['localFilePath'] as String?,
  );

  Song copyWith({
    String? id,
    String? title,
    String? artist,
    String? album,
    int? duration,
    String? image,
    String? streamUrl,
    bool? isRestricted,
    String? localFilePath,
  }) {
    return Song(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      duration: duration ?? this.duration,
      image: image ?? this.image,
      streamUrl: streamUrl ?? this.streamUrl,
      isRestricted: isRestricted ?? this.isRestricted,
      localFilePath: localFilePath ?? this.localFilePath,
    );
  }

  String get formattedDuration {
    if (duration <= 0) return '--:--';
    final minutes = duration ~/ 60;
    final seconds = duration % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  static final RegExp _fromTagRegex = RegExp(
    r'\s*[\(\[]\s*from\s+["\x27].*?["\x27]\s*[\)\]]|\s*-\s*from\s+["\x27].*?["\x27]',
    caseSensitive: false,
  );
  static final RegExp _featTagRegex = RegExp(
    r'\s*[\(\[]\s*(feat\.|ft\.|featuring)\s+.*?[\)\]]',
    caseSensitive: false,
  );
  static final RegExp _artistSplitRegex = RegExp(r'[,&]|feat\.|ft\.', caseSensitive: false);

  /// Normalizes a song title for duplicate detection while keeping distinct
  /// versions (e.g., Remix, Lofi, Acoustic, Live) separate.
  static String normalizeTitle(String title) {
    return title
        .toLowerCase()
        .replaceAll(_fromTagRegex, '')
        .replaceAll(_featTagRegex, '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static Set<String> _artistTokens(String artist) {
    return artist
        .toLowerCase()
        .split(_artistSplitRegex)
        .map((a) => a.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((a) => a.isNotEmpty && a != 'unknown artist' && a != 'various artists')
        .toSet();
  }

  /// Returns true if [a] and [b] represent the same track.
  static bool isSameTrack(Song a, Song b) {
    if (a.id.isNotEmpty && a.id == b.id) return true;

    final normA = normalizeTitle(a.title);
    final normB = normalizeTitle(b.title);
    if (normA.isEmpty || normA != normB) return false;

    final artistsA = _artistTokens(a.artist);
    final artistsB = _artistTokens(b.artist);
    if (artistsA.isNotEmpty && artistsB.isNotEmpty) {
      return artistsA.intersection(artistsB).isNotEmpty;
    }

    return a.duration == 0 || b.duration == 0 || (a.duration - b.duration).abs() <= 5;
  }

  /// Removes duplicate songs while preserving original order.
  static List<Song> deduplicate(List<Song> songs) {
    final result = <Song>[];
    final seenIds = <String>{};
    final byTitle = <String, List<Song>>{};

    for (final song in songs) {
      if (song.id.isNotEmpty && seenIds.contains(song.id)) continue;

      final norm = normalizeTitle(song.title);
      final candidates = byTitle[norm];
      if (candidates != null && candidates.any((existing) => isSameTrack(existing, song))) {
        continue;
      }

      result.add(song);
      if (song.id.isNotEmpty) seenIds.add(song.id);
      byTitle.putIfAbsent(norm, () => []).add(song);
    }

    return result;
  }
}
