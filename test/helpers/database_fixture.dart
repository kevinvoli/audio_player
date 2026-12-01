import 'package:audio_player/database/database_helper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

var _ffiReady = false;

/// Ouvre une base vierge en mémoire (sqflite ffi) hors de l'horloge simulée.
/// À refermer avec `DatabaseHelper.resetForTest` en fin de test.
Future<void> openInMemoryDatabase(WidgetTester tester) {
  if (!_ffiReady) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    _ffiReady = true;
  }
  return tester.runAsync(() async {
    await DatabaseHelper.resetForTest();
    await DatabaseHelper.openForTest(inMemoryDatabasePath);
  });
}
