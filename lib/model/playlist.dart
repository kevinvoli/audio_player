class Playlist {
  final int? id;
  final String name;
  final DateTime createdAt;
  List<String> songPaths;

  Playlist({
    this.id,
    required this.name,
    required this.createdAt,
    this.songPaths = const [],
  });

  factory Playlist.fromMap(Map<String, dynamic> map) => Playlist(
    id: map['id'] as int?,
    name: map['name'] as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
  );
}

class PlaylistSummary {
  final int id;
  final String name;
  final int songCount;

  const PlaylistSummary({
    required this.id,
    required this.name,
    required this.songCount,
  });
}
