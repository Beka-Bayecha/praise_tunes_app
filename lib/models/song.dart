class Song {
  const Song({
    required this.title,
    required this.artist,
    required this.category,
    required this.icon,
    this.path,
    this.artworkPath,
    this.dominantColor,
  });

  final String title;
  final String artist;
  final String category;
  final String icon;
  final String? path;
  final String? artworkPath;
  final String? dominantColor;

  String get id => path ?? '$title::$artist';

  Map<String, String> toJson() {
    final json = {
      'title': title,
      'artist': artist,
      'category': category,
      'icon': icon,
    };
    final value = path;
    if (value != null) json['path'] = value;
    final artwork = artworkPath;
    if (artwork != null) json['artworkPath'] = artwork;
    final color = dominantColor;
    if (color != null) json['dominantColor'] = color;
    return json;
  }

  factory Song.fromJson(Map<dynamic, dynamic> json) => Song(
    title: json['title']?.toString() ?? 'Untitled',
    artist: json['artist']?.toString() ?? 'Unknown Artist',
    category: json['category']?.toString() ?? 'Music',
    icon: json['icon']?.toString() ?? '🎵',
    path: json['path']?.toString(),
    artworkPath: json['artworkPath']?.toString(),
    dominantColor: json['dominantColor']?.toString(),
  );
}
