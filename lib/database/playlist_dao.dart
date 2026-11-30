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
    final rows = await db.query(
      'playlists',
      orderBy: 'created_at DESC, id DESC',
    );
    final playlists = rows.map((r) => Playlist.fromMap(r)).toList();

    final songRows = await db.query(
      'playlist_songs',
      columns: ['playlist_id', 'song_path'],
      where: 'playlist_id IN (SELECT id FROM playlists)',
      orderBy: 'playlist_id, position',
    );
    final byPlaylist = <int, List<String>>{};
    for (final r in songRows) {
      byPlaylist
          .putIfAbsent(r['playlist_id']! as int, () => [])
          .add(r['song_path']! as String);
    }
    for (final p in playlists) {
      p.songPaths = byPlaylist[p.id] ?? [];
    }
    return playlists;
  }

  static Future<List<PlaylistSummary>> getSummaries() async {
    final db = await DatabaseHelper.database;
    final rows = await db.rawQuery('''
      SELECT p.id AS id, p.name AS name, COUNT(ps.id) AS song_count
      FROM playlists p
      LEFT JOIN playlist_songs ps ON ps.playlist_id = p.id
      GROUP BY p.id, p.name, p.created_at
      ORDER BY p.created_at DESC, p.id DESC
    ''');
    return rows
        .map(
          (r) => PlaylistSummary(
            id: r['id']! as int,
            name: r['name']! as String,
            songCount: r['song_count']! as int,
          ),
        )
        .toList();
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
    await db.transaction((txn) async {
      await txn.delete(
        'playlist_songs',
        where: 'playlist_id = ?',
        whereArgs: [id],
      );
      await txn.delete('playlists', where: 'id = ?', whereArgs: [id]);
    });
  }

  static Future<void> addSong(int playlistId, String songPath) async {
    final db = await DatabaseHelper.database;
    await db.transaction((txn) async {
      await txn.rawInsert(
        'INSERT OR IGNORE INTO playlist_songs '
        '(playlist_id, song_path, position) '
        'SELECT ?, ?, COALESCE(MAX(position), -1) + 1 '
        'FROM playlist_songs WHERE playlist_id = ?',
        [playlistId, songPath, playlistId],
      );
    });
  }

  static Future<void> removeSong(int playlistId, String songPath) async {
    final db = await DatabaseHelper.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'playlist_songs',
        columns: ['position'],
        where: 'playlist_id = ? AND song_path = ?',
        whereArgs: [playlistId, songPath],
      );
      if (rows.isEmpty) return;
      final position = rows.first['position']! as int;
      await txn.delete(
        'playlist_songs',
        where: 'playlist_id = ? AND song_path = ?',
        whereArgs: [playlistId, songPath],
      );
      await txn.rawUpdate(
        'UPDATE playlist_songs SET position = position - 1 '
        'WHERE playlist_id = ? AND position > ?',
        [playlistId, position],
      );
    });
  }

  static Future<void> reorderSongs(
    int playlistId,
    List<String> orderedPaths,
  ) async {
    final db = await DatabaseHelper.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'playlist_songs',
        columns: ['song_path'],
        where: 'playlist_id = ?',
        whereArgs: [playlistId],
      );
      final existing = rows.map((r) => r['song_path']! as String).toSet();
      final requested = orderedPaths.toSet();
      if (requested.length != orderedPaths.length ||
          orderedPaths.length != existing.length ||
          !existing.containsAll(requested)) {
        throw ArgumentError(
          'orderedPaths doit être une permutation des morceaux de la playlist',
        );
      }
      final batch = txn.batch();
      for (var i = 0; i < orderedPaths.length; i++) {
        batch.update(
          'playlist_songs',
          {'position': i},
          where: 'playlist_id = ? AND song_path = ?',
          whereArgs: [playlistId, orderedPaths[i]],
        );
      }
      await batch.commit(noResult: true);
    });
  }
}
