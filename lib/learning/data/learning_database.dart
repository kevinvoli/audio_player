import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

typedef LearningMigration = Future<void> Function(DatabaseExecutor db);

class LearningDatabase {
  static const String fileName = 'vlecteur_learning.db';
  static const String modulesTable = 'learning_modules';

  static final Map<String, List<LearningMigration>> _modules = {};
  static final Map<String, List<LearningMigration>> _pending = {};
  static Future<Database>? _opening;
  static Future<void> _migrating = Future<void>.value();

  /// N'ouvre ni ne crée jamais la base : la migration a lieu à l'ouverture,
  /// ou au prochain accès à [database] si elle est déjà ouverte.
  static void register(String module, List<LearningMigration> migrations) {
    if (identical(_modules[module], migrations)) return;
    _modules[module] = migrations;
    _pending[module] = migrations;
  }

  static Future<Database> get database async {
    final db = await (_opening ??= _open(_openDefault));
    await _migratePending(db);
    return db;
  }

  @visibleForTesting
  static Future<Database> openForTest(
    String path, {
    DatabaseFactory? factory,
  }) async {
    final db = await (_opening = _open(() => _openAt(path, factory: factory)));
    await _migratePending(db);
    return db;
  }

  @visibleForTesting
  static Future<void> resetForTest() async {
    final opening = _opening;
    _opening = null;
    _modules.clear();
    _pending.clear();
    try {
      await _migrating;
    } on Object {
      // l'échec a déjà été remonté à l'appelant concerné
    }
    _migrating = Future<void>.value();
    if (opening == null) return;
    try {
      await (await opening).close();
    } on Object {
      // ouverture échouée : rien à fermer
    }
  }

  static Future<Database> _open(Future<Database> Function() opener) async {
    try {
      return await opener();
    } on Object {
      _opening = null;
      rethrow;
    }
  }

  static Future<Database> _openDefault() async =>
      _openAt(join(await getDatabasesPath(), fileName));

  static Future<Database> _openAt(String path, {DatabaseFactory? factory}) {
    final options = OpenDatabaseOptions(
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onOpen: (db) => db.execute(
        'CREATE TABLE IF NOT EXISTS $modulesTable ('
        'module TEXT PRIMARY KEY, '
        'version INTEGER NOT NULL)',
      ),
    );
    return (factory ?? databaseFactory).openDatabase(path, options: options);
  }

  // Les migrations sont sérialisées : un second appelant attend la fin de
  // celles lancées par le premier avant d'obtenir la base.
  static Future<void> _migratePending(Database db) {
    final run = _migrating.then((_) => _runPending(db));
    _migrating = run.then((_) {}, onError: (Object _) {});
    return run;
  }

  static Future<void> _runPending(Database db) async {
    final batch = Map.of(_pending);
    // Un module en échec n'est pas retenté (sauf nouvelle liste ou
    // redémarrage) : un module cassé ne doit pas faire échouer chaque accès
    // des autres.
    _pending.clear();
    Object? firstError;
    StackTrace? firstStack;
    for (final entry in batch.entries) {
      try {
        await _migrateModule(db, entry.key, entry.value);
      } on Object catch (error, stack) {
        firstError ??= error;
        firstStack ??= stack;
      }
    }
    if (firstError != null) {
      Error.throwWithStackTrace(firstError, firstStack!);
    }
  }

  static Future<void> _migrateModule(
    Database db,
    String module,
    List<LearningMigration> migrations,
  ) => db.transaction((txn) async {
    final rows = await txn.query(
      modulesTable,
      columns: ['version'],
      where: 'module = ?',
      whereArgs: [module],
    );
    final current = rows.isEmpty ? 0 : rows.first['version']! as int;
    if (current >= migrations.length) return;
    for (var i = current; i < migrations.length; i++) {
      await migrations[i](txn);
    }
    await txn.insert(modulesTable, {
      'module': module,
      'version': migrations.length,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  });
}
