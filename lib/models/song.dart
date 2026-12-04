class Song {
  const Song({
    required this.title,
    required this.artist,
    required this.category,
    required this.icon,
    this.path,
    this.artworkPath,
    this.artworkUrl,
    this.album,
    this.dominantColor,
    this.supabaseId,
    this.audioPath,
    this.source = 'local',
  });

  final String title;
  final String artist;
  final String category;
  final String icon;

  // Music stored locally on the phone.
  final String? path;

  // Artwork and appearance.
  final String? artworkPath;
  final String? artworkUrl;
  final String? album;
  final String? dominantColor;

  // Online music information.
  final String? supabaseId;
  final String? audioPath;
  final String source;

  String get id => supabaseId ?? path ?? audioPath ?? '$title::$artist';

  bool get isLocal => path?.isNotEmpty == true;

  bool get isSupabaseMusic => audioPath?.isNotEmpty == true;

  Song copyWith({String? title, String? path}) => Song(
    title: title ?? this.title,
    artist: artist,
    category: category,
    icon: icon,
    path: path ?? this.path,
    artworkPath: artworkPath,
    artworkUrl: artworkUrl,
    album: album,
    dominantColor: dominantColor,
    supabaseId: supabaseId,
    audioPath: audioPath,
    source: source,
  );

  Map<String, String> toJson() {
    final json = <String, String>{
      'title': title,
      'artist': artist,
      'category': category,
      'icon': icon,
      'source': source,
    };

    if (path != null) json['path'] = path!;
    if (artworkPath != null) {
      json['artworkPath'] = artworkPath!;
    }
    if (artworkUrl != null) {
      json['artworkUrl'] = artworkUrl!;
    }
    if (album != null) json['album'] = album!;
    if (dominantColor != null) {
      json['dominantColor'] = dominantColor!;
    }
    if (supabaseId != null) {
      json['supabaseId'] = supabaseId!;
    }
    if (audioPath != null) {
      json['audioPath'] = audioPath!;
    }

    return json;
  }

  factory Song.fromJson(Map<dynamic, dynamic> json) {
    final path = json['path']?.toString();
    final category = json['category']?.toString() ?? 'Music';
    return Song(
      title: json['title']?.toString() ?? 'Untitled',
      artist: json['artist']?.toString() ?? 'Unknown Artist',
      category: category,
      icon: json['icon']?.toString() ?? '🎵',
      path: path,
      artworkPath: json['artworkPath']?.toString(),
      artworkUrl: json['artworkUrl']?.toString(),
      album:
          json['album']?.toString() ??
          (path?.startsWith('content://') == true ? category : null),
      dominantColor: json['dominantColor']?.toString(),
      supabaseId: json['supabaseId']?.toString(),
      audioPath: json['audioPath']?.toString(),
      source: json['source']?.toString() ?? 'local',
    );
  }
}
