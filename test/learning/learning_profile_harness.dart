import 'dart:io';

import 'package:audio_player/learning/data/content_profile_changes.dart';
import 'package:audio_player/learning/data/content_profile_dao.dart';
import 'package:audio_player/learning/data/core_module.dart';
import 'package:audio_player/learning/data/learning_database.dart';
import 'package:audio_player/learning/learning_settings.dart';
import 'package:audio_player/learning/models/content_profile.dart';
import 'package:audio_player/model/song.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Base `vlecteur_learning.db` temporaire (sqflite ffi) et fichiers audio
/// factices. Utilisée par [profileTestWidgets], qui libère la base en fin de
/// test : les `tearDown` d'un `testWidgets` ne supportent pas l'E/S réelle.
final profileFixture = ProfileFixture();

void profileTestWidgets(
  String description,
  Future<void> Function(WidgetTester tester) body,
) {
  testWidgets(description, (tester) async {
    try {
      await body(tester);
    } finally {
      await tester.runAsync(profileFixture.tearDown);
    }
  });
}

class ProfileFixture {
  Directory? _dir;
  Database? _db;

  Directory get dir => _dir!;

  Future<void> setUp(WidgetTester tester) async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    learningEnabled.value = false;
    contentProfilesRevision.value = 0;
    _dir = Directory.systemTemp.createTempSync('profile_widget_test');
    LearningDatabase.register(coreModule, coreMigrations);
    _db = await tester.runAsync(
      () => LearningDatabase.openForTest(
        p.join(dir.path, 'test.db'),
        factory: databaseFactoryFfi,
      ),
    );
  }

  Future<void> tearDown() async {
    learningEnabled.value = false;
    await LearningDatabase.resetForTest();
    final dir = _dir;
    if (dir != null && dir.existsSync()) dir.deleteSync(recursive: true);
    _dir = null;
    _db = null;
  }

  /// Fichier audio factice existant sur disque.
  Song song(String name, {String? title, String? artist}) {
    final file = File(p.join(dir.path, name))..writeAsBytesSync([0]);
    return Song(path: file.path, title: title, artist: artist);
  }

  /// Supprime la table : toute lecture ou écriture du DAO échoue ensuite.
  // Passe par la base ouverte au setUp : `LearningDatabase.database` attend
  // des migrations liées à la zone simulée, que runAsync ne fait pas avancer.
  Future<void> breakTable(WidgetTester tester) =>
      tester.runAsync(() => _db!.execute('DROP TABLE content_profiles'));

  /// Recrée la table, avec [profiles] insérés directement (le DAO, lancé
  /// depuis runAsync, attendrait des migrations liées à la zone simulée).
  Future<void> restoreTable(
    WidgetTester tester, {
    List<ContentProfile> profiles = const [],
  }) => tester.runAsync(() async {
    final db = _db!;
    await coreMigrations.first(db);
    for (final profile in profiles) {
      await db.insert('content_profiles', {
        ...profile.toJson(),
        'updated_at': 0,
      });
    }
  });

  String missingPath(String name) => p.join(dir.path, name);

  Future<void> seed(WidgetTester tester, List<ContentProfile> profiles) async {
    await tester.runAsync(() async {
      for (final profile in profiles) {
        await ContentProfileDao.upsert(profile);
      }
    });
  }

  // Lancée dans la zone du test, comme les accès des widgets : les accès
  // réels de la base sont sérialisés avec ceux déjà lancés par la page.
  Future<ContentProfile?> read(WidgetTester tester, String path) async {
    final profile = ContentProfileDao.get(path);
    await settleDb(tester);
    return profile;
  }
}

/// Vrai si une vue écoute encore [contentProfilesRevision] (détection de fuite).
// ignore: invalid_use_of_protected_member
bool get profileRevisionHasListeners => contentProfilesRevision.hasListeners;

/// Laisse les accès base (hors horloge simulée) se terminer, puis repeint.
Future<void> settleDb(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

Future<void> expectGuidelines(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
}
