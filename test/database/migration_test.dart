import 'dart:io';

import 'package:audio_player/database/database_helper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' show Sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _createV1(String path) async {
  final db = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE playlists (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE playlist_songs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            playlist_id INTEGER NOT NULL,
            song_path TEXT NOT NULL,
            position INTEGER NOT NULL,
            FOREIGN KEY (playlist_id) REFERENCES playlists(id) ON DELETE CASCADE
          )
        ''');
      },
    ),
  );
  await db.insert('playlists', {'id': 1, 'name': 'un', 'created_at': 1});
  await db.insert('playlists', {'id': 2, 'name': 'deux', 'created_at': 2});
  await db.insert('playlists', {'id': 3, 'name': 'vide', 'created_at': 3});

  Future<void> song(int id, int playlist, String path, int position) =>
      db.insert('playlist_songs', {
        'id': id,
        'playlist_id': playlist,
        'song_path': path,
        'position': position,
      });

  // playlist 1 : doublon de 'a' (positions 5 et 0), trou dans les positions
  await song(1, 1, 'b', 7);
  await song(2, 1, 'a', 5);
  await song(3, 1, 'c', 9);
  await song(4, 1, 'a', 0);
  await song(5, 1, 'b', 7);
  // playlist 2 : positions dupliquées, ordre départagé par id
  await song(6, 2, 'x', 1);
  await song(7, 2, 'y', 1);
  await song(8, 2, 'z', 0);
  // doublon à position égale : le plus petit id est conservé
  await song(9, 2, 'z', 0);
  // ligne orpheline
  await song(10, 99, 'orphan', 0);
  await db.close();
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('migration_v1_v2');
  });

  tearDown(() async {
    await DatabaseHelper.resetForTest();
    tmp.deleteSync(recursive: true);
  });

  test(
    'migration v1 vers v2 sur une base avec doublons et orphelins',
    () async {
      final path = p.join(tmp.path, 'v1.db');
      await _createV1(path);

      final db = await DatabaseHelper.openForTest(path);

      expect(await db.getVersion(), 2);
      expect(
        Sqflite.firstIntValue(await db.rawQuery('PRAGMA foreign_keys')),
        1,
      );

      expect(
        await db.query('playlist_songs', where: 'playlist_id = 99'),
        isEmpty,
      );

      final duplicates = await db.rawQuery('''
      SELECT playlist_id, song_path FROM playlist_songs
      GROUP BY playlist_id, song_path HAVING COUNT(*) > 1
    ''');
      expect(duplicates, isEmpty);

      Future<List<Map<String, Object?>>> rows(int playlist) => db.query(
        'playlist_songs',
        columns: ['id', 'song_path', 'position'],
        where: 'playlist_id = ?',
        whereArgs: [playlist],
        orderBy: 'position',
      );

      final first = await rows(1);
      expect(first.map((r) => r['song_path']), ['a', 'b', 'c']);
      expect(first.map((r) => r['position']), [0, 1, 2]);
      expect(first.map((r) => r['id']), [4, 1, 3]);

      final second = await rows(2);
      expect(second.map((r) => r['song_path']), ['z', 'x', 'y']);
      expect(second.map((r) => r['position']), [0, 1, 2]);
      expect(second.first['id'], 8);

      final indexes = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'index' "
        "AND name IN ('idx_playlist_songs_playlist', 'ux_playlist_song')",
      );
      expect(indexes.map((r) => r['name']).toSet(), {
        'idx_playlist_songs_playlist',
        'ux_playlist_song',
      });

      expect(
        () => db.insert('playlist_songs', {
          'playlist_id': 1,
          'song_path': 'a',
          'position': 3,
        }),
        throwsA(isA<DatabaseException>()),
      );
    },
  );

  test('une base neuve est créée directement en v2', () async {
    final db = await DatabaseHelper.openForTest(p.join(tmp.path, 'new.db'));

    expect(await db.getVersion(), 2);
    expect(Sqflite.firstIntValue(await db.rawQuery('PRAGMA foreign_keys')), 1);
    final indexes = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'index' "
      "AND name IN ('idx_playlist_songs_playlist', 'ux_playlist_song')",
    );
    expect(indexes, hasLength(2));
  });
}
