class Song {
  const Song({
    required this.title,
    required this.artist,
    required this.category,
    required this.icon,
    this.path,
    this.artworkPath,
    this.artworkUrl,
    this.dominantColor,
    this.supabaseId,
    this.audiusTrackId,
    this.audiusStreamUrl,
    this.audioPath,
    this.externalAudioUrl,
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
  final String? dominantColor;

  // Online music information.
  final String? supabaseId;
  final String? audiusTrackId;
  final String? audiusStreamUrl;
  final String? audioPath;
  final String? externalAudioUrl;
  final String source;

  String get id =>
      supabaseId ??
      (audiusTrackId == null ? null : 'audius:$audiusTrackId') ??
      path ??
      audioPath ??
      externalAudioUrl ??
      '$title::$artist';

  bool get isLocal => path?.isNotEmpty == true;

  bool get isSupabaseMusic => audioPath?.isNotEmpty == true;

  bool get isAudiusMusic => audiusTrackId?.isNotEmpty == true;

  bool get isExternalMusic => externalAudioUrl?.isNotEmpty == true;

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
    if (dominantColor != null) {
      json['dominantColor'] = dominantColor!;
    }
    if (supabaseId != null) {
      json['supabaseId'] = supabaseId!;
    }
    if (audiusTrackId != null) {
      json['audiusTrackId'] = audiusTrackId!;
    }
    if (audiusStreamUrl != null) {
      json['audiusStreamUrl'] = audiusStreamUrl!;
    }
    if (audioPath != null) {
      json['audioPath'] = audioPath!;
    }
    if (externalAudioUrl != null) {
      json['externalAudioUrl'] = externalAudioUrl!;
    }

    return json;
  }

  factory Song.fromJson(Map<dynamic, dynamic> json) {
    return Song(
      title: json['title']?.toString() ?? 'Untitled',
      artist: json['artist']?.toString() ?? 'Unknown Artist',
      category: json['category']?.toString() ?? 'Music',
      icon: json['icon']?.toString() ?? '🎵',
      path: json['path']?.toString(),
      artworkPath: json['artworkPath']?.toString(),
      artworkUrl: json['artworkUrl']?.toString(),
      dominantColor: json['dominantColor']?.toString(),
      supabaseId: json['supabaseId']?.toString(),
      audiusTrackId: json['audiusTrackId']?.toString(),
      audiusStreamUrl: json['audiusStreamUrl']?.toString(),
      audioPath: json['audioPath']?.toString(),
      externalAudioUrl: json['externalAudioUrl']?.toString(),
      source: json['source']?.toString() ?? 'local',
    );
  }
}
