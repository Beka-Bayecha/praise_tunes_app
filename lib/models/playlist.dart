class Playlist {
  const Playlist({
    required this.id,
    required this.name,
    required this.songIds,
  });

  final String id;
  final String name;
  final List<String> songIds;

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'songIds': songIds,
  };

  factory Playlist.fromJson(Map<dynamic, dynamic> json) => Playlist(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? 'Playlist',
    songIds: (json['songIds'] as List? ?? const []).map((id) => '$id').toList(),
  );
}