import 'package:audio_player/database/database_helper.dart';
import 'package:audio_player/database/playlist_dao.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart' show Sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<List<Map<String, Object?>>> _rows(int playlistId) async {
  final db = await DatabaseHelper.database;
  return db.query(
    'playlist_songs',
    where: 'playlist_id = ?',
    whereArgs: [playlistId],
    orderBy: 'position',
  );
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUp(() async {
    await DatabaseHelper.resetForTest();
    await DatabaseHelper.openForTest(inMemoryDatabasePath);
  });

  tearDown(DatabaseHelper.resetForTest);

  test(
    'addSong deux fois donne une seule ligne et des positions contiguës',
    () async {
      final id = await PlaylistDao.createPlaylist('p');
      await PlaylistDao.addSong(id, 'a');
      await PlaylistDao.addSong(id, 'a');
      await PlaylistDao.addSong(id, 'b');
      await PlaylistDao.addSong(id, 'c');

      final rows = await _rows(id);
      expect(rows.map((r) => r['song_path']), ['a', 'b', 'c']);
      expect(rows.map((r) => r['position']), [0, 1, 2]);
    },
  );

  test('removeSong renumérote les positions suivantes', () async {
    final id = await PlaylistDao.createPlaylist('p');
    for (final p in ['a', 'b', 'c', 'd']) {
      await PlaylistDao.addSong(id, p);
    }
    await PlaylistDao.removeSong(id, 'b');
    await PlaylistDao.removeSong(id, 'inconnu');

    final rows = await _rows(id);
    expect(rows.map((r) => r['song_path']), ['a', 'c', 'd']);
    expect(rows.map((r) => r['position']), [0, 1, 2]);
  });

  test('deletePlaylist supprime les playlist_songs', () async {
    final id = await PlaylistDao.createPlaylist('p');
    final other = await PlaylistDao.createPlaylist('q');
    await PlaylistDao.addSong(id, 'a');
    await PlaylistDao.addSong(id, 'b');
    await PlaylistDao.addSong(other, 'a');

    await PlaylistDao.deletePlaylist(id);

    final db = await DatabaseHelper.database;
    expect(
      Sqflite.firstIntValue(
        await db.rawQuery(
          'SELECT COUNT(*) FROM playlist_songs WHERE playlist_id = ?',
          [id],
        ),
      ),
      0,
    );
    expect(await PlaylistDao.getPlaylist(id), isNull);
    expect(await _rows(other), hasLength(1));
  });

  test(
    'la suppression d\'une playlist cascade avec foreign_keys actif',
    () async {
      final id = await PlaylistDao.createPlaylist('p');
      await PlaylistDao.addSong(id, 'a');
      final db = await DatabaseHelper.database;

      await db.delete('playlists', where: 'id = ?', whereArgs: [id]);

      expect(
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM playlist_songs'),
        ),
        0,
      );
    },
  );

  test(
    'getAllPlaylists respecte l\'ordre des playlists et des morceaux',
    () async {
      final first = await PlaylistDao.createPlaylist('première');
      final second = await PlaylistDao.createPlaylist('seconde');
      final empty = await PlaylistDao.createPlaylist('vide');
      for (final p in ['x', 'y', 'z']) {
        await PlaylistDao.addSong(first, p);
      }
      await PlaylistDao.addSong(second, 'm');
      await PlaylistDao.addSong(second, 'n');
      await PlaylistDao.reorderSongs(first, ['z', 'x', 'y']);

      final all = await PlaylistDao.getAllPlaylists();

      expect(all.map((p) => p.id), [empty, second, first]);
      expect(all[0].songPaths, isEmpty);
      expect(all[1].songPaths, ['m', 'n']);
      expect(all[2].songPaths, ['z', 'x', 'y']);
    },
  );

  test(
    'getSummaries renvoie les bons songCount, playlist vide comprise',
    () async {
      final a = await PlaylistDao.createPlaylist('a');
      final b = await PlaylistDao.createPlaylist('b');
      await PlaylistDao.addSong(a, 'x');
      await PlaylistDao.addSong(a, 'y');

      final summaries = await PlaylistDao.getSummaries();

      expect(summaries.map((s) => s.id), [b, a]);
      expect(summaries.map((s) => s.name), ['b', 'a']);
      expect(summaries.map((s) => s.songCount), [0, 2]);
    },
  );

  test('reorderSongs applique le nouvel ordre', () async {
    final id = await PlaylistDao.createPlaylist('p');
    for (final p in ['a', 'b', 'c']) {
      await PlaylistDao.addSong(id, p);
    }

    await PlaylistDao.reorderSongs(id, ['c', 'a', 'b']);

    expect(await PlaylistDao.getSongPaths(id), ['c', 'a', 'b']);
    expect((await _rows(id)).map((r) => r['position']), [0, 1, 2]);
  });

  test(
    'reorderSongs rejette une liste qui n est pas une permutation',
    () async {
      final id = await PlaylistDao.createPlaylist('p');
      for (final p in ['a', 'b', 'c']) {
        await PlaylistDao.addSong(id, p);
      }

      for (final invalid in [
        ['a', 'b'],
        ['a', 'b', 'c', 'd'],
        ['a', 'a', 'b'],
        ['a', 'b', 'x'],
      ]) {
        await expectLater(
          PlaylistDao.reorderSongs(id, invalid),
          throwsArgumentError,
        );
      }

      expect(await PlaylistDao.getSongPaths(id), ['a', 'b', 'c']);
    },
  );
}
