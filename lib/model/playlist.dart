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

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory Playlist.fromMap(Map<String, dynamic> map) => Playlist(
        id: map['id'] as int?,
        name: map['name'] as String,
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      );
}
