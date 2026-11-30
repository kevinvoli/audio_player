import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static const int schemaVersion = 2;

  static Database? _db;

  static Future<Database> get database async {
    _db ??= await _initDb();
    return _db!;
  }

  @visibleForTesting
  static Future<Database> openForTest(
    String path, {
    DatabaseFactory? factory,
  }) async => _db = await _openAt(path, factory: factory);

  static Future<Database> _openAt(String path, {DatabaseFactory? factory}) {
    final options = OpenDatabaseOptions(
      version: schemaVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    return (factory ?? databaseFactory).openDatabase(path, options: options);
  }

  @visibleForTesting
  static Future<void> resetForTest() async {
    final db = _db;
    _db = null;
    await db?.close();
  }

  static Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    return _openAt(join(dbPath, 'vlecteur.db'));
  }

  static Future<void> _onConfigure(Database db) =>
      db.execute('PRAGMA foreign_keys = ON');

  static Future<void> _onCreate(Database db, int version) async {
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
    await _createIndexes(db);
  }

  // sqflite exécute déjà onUpgrade dans une transaction : pas de transaction
  // imbriquée ici, une erreur annule toute la migration.
  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    for (var version = oldVersion + 1; version <= newVersion; version++) {
      switch (version) {
        case 2:
          await _migrateV1ToV2(db);
      }
    }
  }

  static Future<void> _migrateV1ToV2(Database db) async {
    await _createPlaylistIndex(db);
    await db.execute(
      'DELETE FROM playlist_songs '
      'WHERE playlist_id NOT IN (SELECT id FROM playlists)',
    );
    await db.execute('''
      DELETE FROM playlist_songs WHERE id NOT IN (
        SELECT MIN(id) FROM playlist_songs ps
        WHERE position = (
          SELECT MIN(position) FROM playlist_songs
          WHERE playlist_id = ps.playlist_id AND song_path = ps.song_path
        )
        GROUP BY playlist_id, song_path
      )
    ''');
    await _renumberPositions(db);
    await _createUniqueIndex(db);
  }

  // Pas de ROW_NUMBER : SQLite des appareils minSdk 21 ne supporte pas les
  // fonctions de fenêtre.
  static Future<void> _renumberPositions(Database db) async {
    final rows = await db.query(
      'playlist_songs',
      columns: ['id', 'playlist_id', 'position'],
      orderBy: 'playlist_id, position, id',
    );
    final batch = db.batch();
    int? currentPlaylist;
    var next = 0;
    for (final row in rows) {
      final playlistId = row['playlist_id']! as int;
      if (playlistId != currentPlaylist) {
        currentPlaylist = playlistId;
        next = 0;
      }
      if (row['position'] != next) {
        batch.update(
          'playlist_songs',
          {'position': next},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
      next++;
    }
    await batch.commit(noResult: true);
  }

  static Future<void> _createIndexes(Database db) async {
    await _createPlaylistIndex(db);
    await _createUniqueIndex(db);
  }

  static Future<void> _createPlaylistIndex(Database db) => db.execute(
    'CREATE INDEX idx_playlist_songs_playlist '
    'ON playlist_songs(playlist_id)',
  );

  static Future<void> _createUniqueIndex(Database db) async {
    await db.execute(
      'CREATE UNIQUE INDEX ux_playlist_song '
      'ON playlist_songs(playlist_id, song_path)',
    );
  }
}
