import 'dart:io';

import 'package:audio_player/learning/data/learning_database.dart';
import 'package:audio_player/learning/learning_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../factories/song_factory.dart';
import '../helpers/player_harness.dart';
import '../helpers/widget_harness.dart';
import 'learning_nav_harness.dart';

void main() {
  late WidgetHarness h;
  late Directory dbDir;

  setUpAll(registerAudioFallbacks);

  setUp(() {
    h = createLearningNavHarness();
    SharedPreferences.setMockInitialValues({});
    dbDir = Directory.systemTemp.createTempSync('learning_no_db_test');
  });

  tearDown(() async {
    await disposeLearningNav(h);
    if (dbDir.existsSync()) dbDir.deleteSync(recursive: true);
  });

  File learningFile() => File(p.join(dbDir.path, LearningDatabase.fileName));

  Future<void> pumpNav(WidgetTester tester) async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await tester.runAsync(
      () => databaseFactoryFfi.setDatabasesPath(dbDir.path),
    );
    await pumpLearningNav(tester, h, songs: buildSongs(2));
  }

  testWidgets('mode désactivé : parcourir l\'app n\'ouvre jamais la base', (
    tester,
  ) async {
    await pumpNav(tester);

    await tester.tap(find.byTooltip('Options de « Titre 0 »'));
    await tester.pumpAndSettle();
    expect(find.text("Profil d'apprentissage…"), findsNothing);
    await tester.tapAt(const Offset(1, 1));
    await tester.pumpAndSettle();
    await tester.tap(navLabel('Playlists'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(learningFile().existsSync(), isFalse);
  });

  testWidgets('mode activé : la base est ouverte par la page Apprendre '
      '(garde-fou du test précédent)', (tester) async {
    learningEnabled.value = true;
    await pumpNav(tester);
    await setEnabled(tester, false);
    await setEnabled(tester, true);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );

    final created = learningFile().existsSync();
    await tester.runAsync(LearningDatabase.resetForTest);

    expect(created, isTrue);
  });
}
