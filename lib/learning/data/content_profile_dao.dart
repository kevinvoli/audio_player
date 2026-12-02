import 'package:audio_player/learning/data/core_module.dart';
import 'package:audio_player/learning/data/learning_database.dart';
import 'package:audio_player/learning/models/content_profile.dart';
import 'package:sqflite/sqflite.dart';

class ContentProfileDao {
  static const String _table = 'content_profiles';

  static Future<Database> get _db {
    LearningDatabase.register(coreModule, coreMigrations);
    return LearningDatabase.database;
  }

  static Future<ContentProfile?> get(String songPath) async {
    final db = await _db;
    final rows = await db.query(
      _table,
      where: 'song_path = ?',
      whereArgs: [songPath],
      limit: 1,
    );
    return rows.isEmpty ? null : ContentProfile.fromJson(rows.first);
  }

  // Pas d'INSERT OR REPLACE (supprime puis réinsère : cascade sur les tables
  // enfants) ni d'ON CONFLICT DO UPDATE (SQLite trop ancien au minSdk 21).
  static Future<void> upsert(ContentProfile profile) async {
    final db = await _db;
    final values = {
      ...profile.toJson(),
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    };
    await db.transaction((txn) async {
      final updated = await txn.update(
        _table,
        values,
        where: 'song_path = ?',
        whereArgs: [profile.songPath],
      );
      if (updated == 0) await txn.insert(_table, values);
    });
  }

  static Future<void> delete(String songPath) async {
    final db = await _db;
    await db.delete(_table, where: 'song_path = ?', whereArgs: [songPath]);
  }

  static Future<List<ContentProfile>> listAll() async {
    final db = await _db;
    final rows = await db.query(_table, orderBy: 'song_path');
    return rows.map(ContentProfile.fromJson).toList();
  }

  static Future<List<ContentProfile>> listByLanguage(String language) async {
    final db = await _db;
    final rows = await db.query(
      _table,
      where: 'language = ?',
      whereArgs: [language],
      orderBy: 'song_path',
    );
    return rows.map(ContentProfile.fromJson).toList();
  }
}
