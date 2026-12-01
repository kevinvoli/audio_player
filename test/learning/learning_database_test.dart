import 'dart:io';

import 'package:audio_player/learning/data/core_module.dart';
import 'package:audio_player/learning/data/learning_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<List<String>> _tables(Database db) async {
  final rows = await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type = 'table' "
    "AND name NOT LIKE 'sqlite_%' ORDER BY name",
  );
  return rows.map((r) => r['name']! as String).toList();
}

Future<int?> _version(Database db, String module) async {
  final rows = await db.query(
    'learning_modules',
    where: 'module = ?',
    whereArgs: [module],
  );
  return rows.isEmpty ? null : rows.first['version']! as int;
}

LearningMigration _create(String table) =>
    (db) => db.execute('CREATE TABLE $table (id INTEGER PRIMARY KEY)');

void main() {
  late Directory tmp;
  late String dbPath;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('learning_db_test');
    dbPath = p.join(tmp.path, 'test.db');
  });

  tearDown(() async {
    await LearningDatabase.resetForTest();
    if (tmp.existsSync()) await tmp.delete(recursive: true);
  });

  Future<Database> open() =>
      LearningDatabase.openForTest(dbPath, factory: databaseFactoryFfi);

  test(
    'création : learning_modules, content_profiles, clés étrangères',
    () async {
      LearningDatabase.register(coreModule, coreMigrations);
      final db = await open();

      expect(await _tables(db), ['content_profiles', 'learning_modules']);
      expect(await _version(db, coreModule), 1);
      final pragma = await db.rawQuery('PRAGMA foreign_keys');
      expect(pragma.first['foreign_keys'], 1);
    },
  );

  test('migration en deux versions : seule la v2 est appliquée', () async {
    var v1Runs = 0;
    var v2Runs = 0;
    final v1 = <LearningMigration>[
      (db) async {
        v1Runs++;
        await db.execute('CREATE TABLE t (id INTEGER PRIMARY KEY)');
        await db.insert('t', {'id': 1});
      },
    ];
    LearningDatabase.register('demo', v1);
    var db = await open();
    expect(await _version(db, 'demo'), 1);
    await LearningDatabase.resetForTest();

    LearningDatabase.register('demo', [
      v1.first,
      (db) async {
        v2Runs++;
        await db.execute('ALTER TABLE t ADD COLUMN label TEXT');
        await db.insert('t', {'id': 2, 'label': 'x'});
      },
    ]);
    db = await open();

    expect(v1Runs, 1);
    expect(v2Runs, 1);
    expect(await _version(db, 'demo'), 2);
    final rows = await db.query('t', orderBy: 'id');
    expect(rows.map((r) => r['id']), [1, 2]);
  });

  test('ré-enregistrer un module ne ré-applique rien', () async {
    var runs = 0;
    Future<void> m(DatabaseExecutor db) async {
      runs++;
      await db.execute('CREATE TABLE t (id INTEGER PRIMARY KEY)');
    }

    LearningDatabase.register('demo', [m]);
    final db = await open();
    LearningDatabase.register('demo', [m]);
    await LearningDatabase.database;

    expect(runs, 1);
    expect(await _version(db, 'demo'), 1);
  });

  test(
    'module enregistré après ouverture : migré à l\'accès suivant',
    () async {
      final db = await open();
      expect(await _tables(db), ['learning_modules']);

      LearningDatabase.register('late', [_create('late_t')]);
      await LearningDatabase.database;

      expect(await _tables(db), ['late_t', 'learning_modules']);
      expect(await _version(db, 'late'), 1);
    },
  );

  test('un échec annule le module fautif seulement', () async {
    LearningDatabase.register('good', [_create('good_t')]);
    LearningDatabase.register('bad', [
      _create('bad_t'),
      (db) async {
        await db.execute('INSERT INTO bad_t (id) VALUES (1)');
        throw StateError('boom');
      },
    ]);

    await expectLater(open(), throwsA(isA<StateError>()));
    final db = await LearningDatabase.database;

    expect(await _tables(db), ['good_t', 'learning_modules']);
    expect(await _version(db, 'good'), 1);
    expect(await _version(db, 'bad'), isNull);
  });

  test('l\'ordre d\'enregistrement ne change pas le résultat', () async {
    Future<(List<String>, int?, int?)> run(List<String> order) async {
      final mods = {
        'a': [_create('a_t')],
        'b': [
          _create('b_t'),
          (DatabaseExecutor db) => db.execute('CREATE TABLE b2 (id INTEGER)'),
        ],
      };
      for (final name in order) {
        LearningDatabase.register(name, mods[name]!);
      }
      final path = p.join(tmp.path, 'order_${order.join()}.db');
      final db = await LearningDatabase.openForTest(
        path,
        factory: databaseFactoryFfi,
      );
      final result = (
        await _tables(db),
        await _version(db, 'a'),
        await _version(db, 'b'),
      );
      await LearningDatabase.resetForTest();
      return result;
    }

    final ab = await run(['a', 'b']);
    final ba = await run(['b', 'a']);

    expect(ab.$1, ba.$1);
    expect(ab.$2, ba.$2);
    expect(ab.$3, ba.$3);
    expect(ab.$1, ['a_t', 'b2', 'b_t', 'learning_modules']);
    expect(ab.$2, 1);
    expect(ab.$3, 2);
  });

  test('deux accès simultanés n\'ouvrent la base qu\'une fois', () async {
    final dir = p.join(tmp.path, 'dbs');
    await databaseFactoryFfi.setDatabasesPath(dir);
    LearningDatabase.register('demo', [_create('t')]);

    final results = await Future.wait([
      LearningDatabase.database,
      LearningDatabase.database,
    ]);

    expect(identical(results[0], results[1]), isTrue);
    expect(await _version(results[0], 'demo'), 1);
  });

  test('base absente : register n\'ouvre ni ne crée le fichier', () async {
    final dir = p.join(tmp.path, 'dbs');
    await Directory(dir).create();
    await databaseFactoryFfi.setDatabasesPath(dir);
    final file = File(p.join(dir, LearningDatabase.fileName));

    LearningDatabase.register(coreModule, coreMigrations);
    LearningDatabase.register('demo', [_create('t')]);
    expect(file.existsSync(), isFalse);

    final db = await LearningDatabase.database;
    expect(file.existsSync(), isTrue);
    expect(await _tables(db), ['content_profiles', 'learning_modules', 't']);
  });

  test('un module jamais enregistré ne crée aucune table', () async {
    LearningDatabase.register('known', [_create('known_t')]);
    final db = await open();

    expect(await _tables(db), ['known_t', 'learning_modules']);
    expect(await _version(db, 'unknown'), isNull);
    expect(await _version(db, coreModule), isNull);
  });

  test('liste plus longue enregistrée après ouverture : seule la fin '
      'est appliquée', () async {
    var v1Runs = 0;
    final v1 = <LearningMigration>[
      (db) async {
        v1Runs++;
        await db.execute('CREATE TABLE t (id INTEGER PRIMARY KEY)');
      },
    ];
    LearningDatabase.register('demo', v1);
    final db = await open();
    expect(await _version(db, 'demo'), 1);

    LearningDatabase.register('demo', [v1.first, _create('t2')]);
    await LearningDatabase.database;

    expect(v1Runs, 1);
    expect(await _version(db, 'demo'), 2);
    expect(await _tables(db), ['learning_modules', 't', 't2']);
  });

  test('échec d\'une mise à jour : version et données précédentes '
      'intactes', () async {
    final v1 = <LearningMigration>[
      (db) async {
        await db.execute('CREATE TABLE t (id INTEGER PRIMARY KEY)');
        await db.insert('t', {'id': 1});
      },
    ];
    LearningDatabase.register('demo', v1);
    final db = await open();

    LearningDatabase.register('demo', [
      v1.first,
      (db) async {
        await db.execute('ALTER TABLE t ADD COLUMN label TEXT');
        await db.insert('t', {'id': 2, 'label': 'x'});
        throw StateError('boom');
      },
    ]);
    await expectLater(LearningDatabase.database, throwsA(isA<StateError>()));

    expect(await _version(db, 'demo'), 1);
    expect(await db.query('t'), [
      {'id': 1},
    ]);
  });

  test('après un échec, une liste corrigée est migrée', () async {
    LearningDatabase.register('demo', [(db) async => throw StateError('boom')]);
    final db = await open().then<Database?>(
      (d) => d,
      onError: (Object _) => null,
    );
    expect(db, isNull);
    final opened = await LearningDatabase.database;
    expect(await _version(opened, 'demo'), isNull);

    LearningDatabase.register('demo', [_create('fixed_t')]);
    await LearningDatabase.database;

    expect(await _version(opened, 'demo'), 1);
    expect(await _tables(opened), ['fixed_t', 'learning_modules']);
  });

  test(
    'resetForTest : ferme la base, oublie les modules, idempotent',
    () async {
      await LearningDatabase.resetForTest();

      LearningDatabase.register('old', [_create('old_t')]);
      final first = await open();
      await LearningDatabase.resetForTest();
      await LearningDatabase.resetForTest();
      expect(first.isOpen, isFalse);

      final second = await LearningDatabase.openForTest(
        p.join(tmp.path, 'second.db'),
        factory: databaseFactoryFfi,
      );

      expect(identical(first, second), isFalse);
      expect(await _tables(second), ['learning_modules']);
    },
  );
}
