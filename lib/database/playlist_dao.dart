import 'package:audio_player/database/database_helper.dart';
import 'package:audio_player/model/playlist.dart';

class PlaylistDao {
  static Future<int> createPlaylist(String name) async {
    final db = await DatabaseHelper.database;
    return db.insert('playlists', {
      'name': name,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  static Future<List<Playlist>> getAllPlaylists() async {
    final db = await DatabaseHelper.database;
    final rows = await db.query('playlists', orderBy: 'created_at DESC');
    final playlists = rows.map((r) => Playlist.fromMap(r)).toList();
    for (final p in playlists) {
      p.songPaths = await getSongPaths(p.id!);
    }
    return playlists;
  }

  static Future<Playlist?> getPlaylist(int id) async {
    final db = await DatabaseHelper.database;
    final rows = await db.query('playlists', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    final p = Playlist.fromMap(rows.first);
    p.songPaths = await getSongPaths(id);
    return p;
  }

  static Future<List<String>> getSongPaths(int playlistId) async {
    final db = await DatabaseHelper.database;
    final rows = await db.query(
      'playlist_songs',
      where: 'playlist_id = ?',
      whereArgs: [playlistId],
      orderBy: 'position ASC',
    );
    return rows.map((r) => r['song_path'] as String).toList();
  }

  static Future<void> renamePlaylist(int id, String newName) async {
    final db = await DatabaseHelper.database;
    await db.update(
      'playlists',
      {'name': newName},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<void> deletePlaylist(int id) async {
    final db = await DatabaseHelper.database;
    await db.delete(
      'playlist_songs',
      where: 'playlist_id = ?',
      whereArgs: [id],
    );
    await db.delete('playlists', where: 'id = ?', whereArgs: [id]);
  }

  static Future<void> addSong(int playlistId, String songPath) async {
    final db = await DatabaseHelper.database;
    final existing = await db.query(
      'playlist_songs',
      where: 'playlist_id = ? AND song_path = ?',
      whereArgs: [playlistId, songPath],
    );
    if (existing.isNotEmpty) return;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) as c FROM playlist_songs WHERE playlist_id = ?',
      [playlistId],
    );
    final count = (rows.first['c'] as int?) ?? 0;
    await db.insert('playlist_songs', {
      'playlist_id': playlistId,
      'song_path': songPath,
      'position': count,
    });
  }

  static Future<void> removeSong(int playlistId, String songPath) async {
    final db = await DatabaseHelper.database;
    await db.delete(
      'playlist_songs',
      where: 'playlist_id = ? AND song_path = ?',
      whereArgs: [playlistId, songPath],
    );
  }
}
