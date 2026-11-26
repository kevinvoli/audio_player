import 'package:audio_player/model/import_result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String msg(int loaded, int skipped) =>
      ImportResult(loaded: loaded, skipped: skipped).message;

  group('ImportResult.message', () {
    test('rien chargé ni ignoré', () {
      expect(msg(0, 0), 'Aucun fichier audio dans ce dossier');
    });

    test('un seul morceau, aucun ignoré (singulier)', () {
      expect(msg(1, 0), '1 morceau chargé');
    });

    test('plusieurs morceaux (pluriel)', () {
      expect(msg(3, 0), '3 morceaux chargés');
    });

    test('3 chargés, 1 ignoré', () {
      expect(msg(3, 1), '3 morceaux chargés, 1 ignoré');
    });

    test('1 chargé, 2 ignorés', () {
      expect(msg(1, 2), '1 morceau chargé, 2 ignorés');
    });

    test('aucun lisible, 1 ignoré', () {
      expect(msg(0, 1), 'Aucun morceau lisible, 1 ignoré');
    });

    test('aucun lisible, plusieurs ignorés', () {
      expect(msg(0, 4), 'Aucun morceau lisible, 4 ignorés');
    });

    test('expose loaded et skipped', () {
      const r = ImportResult(loaded: 2, skipped: 5);
      expect(r.loaded, 2);
      expect(r.skipped, 5);
    });
  });
}
