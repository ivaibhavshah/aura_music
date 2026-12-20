enum DialItemType { song, playlist, artist }

class DialItem {
  final String id;
  final DialItemType type;
  final String title;
  final String subtitle;
  final String image;
  final Map<String, dynamic>? payload;

  const DialItem({
    required this.id,
    required this.type,
    required this.title,
    this.subtitle = '',
    this.image = '',
    this.payload,
  });

  String get key => '${type.name}:$id';

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'title': title,
        'subtitle': subtitle,
        'image': image,
        'payload': payload,
      };

  factory DialItem.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'song';
    final parsedType = DialItemType.values.firstWhere(
      (t) => t.name == typeName,
      orElse: () => DialItemType.song,
    );
    return DialItem(
      id: json['id'] as String? ?? '',
      type: parsedType,
      title: json['title'] as String? ?? 'Untitled',
      subtitle: json['subtitle'] as String? ?? '',
      image: json['image'] as String? ?? '',
      payload: json['payload'] is Map
          ? Map<String, dynamic>.from(json['payload'] as Map)
          : null,
    );
  }
}

class ArtistSummary {
  final String name;
  final String image;
  final int trackCount;

  const ArtistSummary({
    required this.name,
    required this.image,
    required this.trackCount,
  });
}
