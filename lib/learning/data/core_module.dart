import 'package:audio_player/learning/data/learning_database.dart';

const String coreModule = 'core';

final List<LearningMigration> coreMigrations = [
  (db) async {
    await db.execute('''
      CREATE TABLE content_profiles (
        song_path TEXT PRIMARY KEY,
        language TEXT NOT NULL,
        level TEXT,
        kind TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_content_profiles_language '
      'ON content_profiles(language)',
    );
  },
];
