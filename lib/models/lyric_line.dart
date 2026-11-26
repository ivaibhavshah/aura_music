class LyricLine {
  final Duration time;
  final String text;

  LyricLine({
    required this.time,
    required this.text,
  });

  @override
  String toString() => '[${time.inMinutes}:${(time.inSeconds % 60).toString().padLeft(2, '0')}] $text';
}

class SongLyrics {
  final String trackName;
  final String artistName;
  final String? plainLyrics;
  final List<LyricLine> syncedLines;
  final bool hasSynced;

  SongLyrics({
    required this.trackName,
    required this.artistName,
    this.plainLyrics,
    this.syncedLines = const [],
    this.hasSynced = false,
  });

  static SongLyrics empty() => SongLyrics(
    trackName: '',
    artistName: '',
    plainLyrics: 'No lyrics available for this track.',
    syncedLines: [],
    hasSynced: false,
  );
}
