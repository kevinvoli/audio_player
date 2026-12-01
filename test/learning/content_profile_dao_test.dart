import 'dart:io';

import 'package:audio_player/learning/data/content_profile_dao.dart';
import 'package:audio_player/learning/data/learning_database.dart';
import 'package:audio_player/learning/models/content_profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tmp;
  late Database db;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('profile_dao_test');
    db = await LearningDatabase.openForTest(
      p.join(tmp.path, 'test.db'),
      factory: databaseFactoryFfi,
    );
  });

  tearDown(() async {
    await LearningDatabase.resetForTest();
    if (tmp.existsSync()) await tmp.delete(recursive: true);
  });

  Future<int> updatedAt(String path) async {
    final rows = await db.query(
      'content_profiles',
      columns: ['updated_at'],
      where: 'song_path = ?',
      whereArgs: [path],
    );
    return rows.single['updated_at']! as int;
  }

  test('get d\'un profil absent renvoie null', () async {
    expect(await ContentProfileDao.get('/a.mp3'), isNull);
  });

  test('upsert insère puis met à jour', () async {
    const first = ContentProfile(songPath: '/a.mp3', kind: ContentKind.speech);
    await ContentProfileDao.upsert(first);

    expect(await ContentProfileDao.get('/a.mp3'), first);
    final inserted = await updatedAt('/a.mp3');
    expect(inserted, greaterThan(0));

    const second = ContentProfile(
      songPath: '/a.mp3',
      level: CefrLevel.b2,
      kind: ContentKind.music,
    );
    await ContentProfileDao.upsert(second);

    expect(await ContentProfileDao.get('/a.mp3'), second);
    expect(await updatedAt('/a.mp3'), greaterThanOrEqualTo(inserted));
    expect(await db.query('content_profiles'), hasLength(1));
  });

  test('upsert sur un profil existant ne déclenche pas de cascade', () async {
    await db.execute(
      'CREATE TABLE child ('
      'id INTEGER PRIMARY KEY, '
      'song_path TEXT NOT NULL REFERENCES content_profiles(song_path) '
      'ON DELETE CASCADE)',
    );
    const profile = ContentProfile(
      songPath: '/a.mp3',
      kind: ContentKind.speech,
    );
    await ContentProfileDao.upsert(profile);
    await db.insert('child', {'id': 1, 'song_path': '/a.mp3'});

    await ContentProfileDao.upsert(
      const ContentProfile(
        songPath: '/a.mp3',
        level: CefrLevel.a2,
        kind: ContentKind.speech,
      ),
    );

    expect(await db.query('child'), hasLength(1));
    expect((await ContentProfileDao.get('/a.mp3'))?.level, CefrLevel.a2);
  });

  test('delete supprime le profil', () async {
    await ContentProfileDao.upsert(
      const ContentProfile(songPath: '/a.mp3', kind: ContentKind.speech),
    );
    await ContentProfileDao.delete('/a.mp3');
    await ContentProfileDao.delete('/absent.mp3');

    expect(await ContentProfileDao.get('/a.mp3'), isNull);
  });

  test('listByLanguage filtre et trie par chemin', () async {
    const c = ContentProfile(songPath: '/c.mp3', kind: ContentKind.speech);
    const a = ContentProfile(songPath: '/a.mp3', kind: ContentKind.music);
    const es = ContentProfile(
      songPath: '/b.mp3',
      language: 'es',
      kind: ContentKind.speech,
    );
    for (final profile in [c, es, a]) {
      await ContentProfileDao.upsert(profile);
    }

    expect(await ContentProfileDao.listByLanguage('en'), [a, c]);
    expect(await ContentProfileDao.listByLanguage('es'), [es]);
    expect(await ContentProfileDao.listByLanguage('de'), isEmpty);
  });

  test('ContentProfileDao ouvre la base par défaut au premier appel '
      'et persiste', () async {
    await LearningDatabase.resetForTest();
    final dir = p.join(tmp.path, 'dbs');
    await Directory(dir).create();
    await databaseFactoryFfi.setDatabasesPath(dir);
    final file = File(p.join(dir, LearningDatabase.fileName));
    const profile = ContentProfile(
      songPath: "/it's 100%_a.mp3",
      level: CefrLevel.c1,
      kind: ContentKind.speech,
    );
    expect(file.existsSync(), isFalse);

    await ContentProfileDao.upsert(profile);
    expect(file.existsSync(), isTrue);

    await LearningDatabase.resetForTest();
    expect(await ContentProfileDao.get(profile.songPath), profile);
  });
}
