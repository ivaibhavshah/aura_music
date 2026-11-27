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
}
