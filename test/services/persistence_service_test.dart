import 'package:audio_player/services/persistence_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('PersistenceService', () {
    test('valeurs par défaut sans données', () async {
      expect(await PersistenceService.loadPlaylist(), isEmpty);
      expect(await PersistenceService.loadCurrentIndex(), 0);
      expect(await PersistenceService.loadCurrentPath(), isNull);
      expect(await PersistenceService.loadPosition(), Duration.zero);
    });

    test('aller-retour du chemin courant', () async {
      await PersistenceService.saveCurrentPath('/musique/a.mp3');
      expect(await PersistenceService.loadCurrentPath(), '/musique/a.mp3');
    });

    test('aller-retour de la playlist, index et position', () async {
      await PersistenceService.savePlaylist(['/a.mp3', '/b.mp3']);
      await PersistenceService.saveCurrentIndex(1);
      await PersistenceService.savePosition(const Duration(seconds: 42));

      expect(await PersistenceService.loadPlaylist(), ['/a.mp3', '/b.mp3']);
      expect(await PersistenceService.loadCurrentIndex(), 1);
      expect(
        await PersistenceService.loadPosition(),
        const Duration(seconds: 42),
      );
    });

    test('clear efface playlist, index, chemin et position', () async {
      await PersistenceService.savePlaylist(['/a.mp3']);
      await PersistenceService.saveCurrentIndex(3);
      await PersistenceService.saveCurrentPath('/a.mp3');
      await PersistenceService.savePosition(const Duration(seconds: 5));

      await PersistenceService.clear();

      expect(await PersistenceService.loadPlaylist(), isEmpty);
      expect(await PersistenceService.loadCurrentIndex(), 0);
      expect(await PersistenceService.loadCurrentPath(), isNull);
      expect(await PersistenceService.loadPosition(), Duration.zero);
    });

    test('clear est idempotent', () async {
      await PersistenceService.saveCurrentPath('/a.mp3');
      await PersistenceService.clear();
      await PersistenceService.clear();
      expect(await PersistenceService.loadCurrentPath(), isNull);
    });

    group('loadPlaylist avec données invalides', () {
      const invalid = {
        'JSON corrompu': '{pas du json',
        'JSON valide mais pas une liste': '{"a":1}',
        'liste de non-chaînes': '[1,2,3]',
        'chaîne vide': '',
      };

      invalid.forEach((name, raw) {
        test('$name -> []', () async {
          SharedPreferences.setMockInitialValues({'playlist_paths': raw});
          expect(await PersistenceService.loadPlaylist(), isEmpty);
        });
      });
    });
  });
}
