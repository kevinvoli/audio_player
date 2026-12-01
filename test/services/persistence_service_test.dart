import 'dart:convert';

import 'package:audio_player/services/persistence_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  const legacyKeys = [
    'playlist_paths',
    'current_index',
    'current_path',
    'current_position_ms',
  ];

  const full = SessionSnapshot(
    paths: ['/a.mp3', '/b.mp3'],
    currentPath: '/b.mp3',
    currentIndex: 1,
    positionMs: 42000,
    shuffle: true,
    loopMode: 'all',
    speed: 1.5,
  );

  void expectSame(SessionSnapshot? actual, SessionSnapshot expected) {
    expect(actual, isNotNull);
    expect(actual!.toJson(), expected.toJson());
  }

  group('SessionSnapshot', () {
    test('aller-retour toJson / fromJson', () {
      expectSame(
        SessionSnapshot.fromJson(
          jsonDecode(jsonEncode(full.toJson())) as Map<String, dynamic>,
        ),
        full,
      );
    });

    test('aller-retour sans morceau courant', () {
      const snapshot = SessionSnapshot(paths: ['/a.mp3']);
      expectSame(
        SessionSnapshot.fromJson(
          jsonDecode(jsonEncode(snapshot.toJson())) as Map<String, dynamic>,
        ),
        snapshot,
      );
    });

    test('fromJson vide : valeurs par défaut', () {
      final snapshot = SessionSnapshot.fromJson(const {});

      expect(snapshot.paths, isEmpty);
      expect(snapshot.currentPath, isNull);
      expect(snapshot.currentIndex, 0);
      expect(snapshot.positionMs, 0);
      expect(snapshot.shuffle, isFalse);
      expect(snapshot.loopMode, 'off');
      expect(snapshot.speed, 1.0);
    });

    test('fromJson avec types invalides : valeurs par défaut', () {
      final snapshot = SessionSnapshot.fromJson(const {
        'paths': 'pas une liste',
        'currentPath': 3,
        'currentIndex': 'x',
        'positionMs': null,
        'shuffle': 'oui',
        'loopMode': 7,
        'speed': 'rapide',
      });

      expect(snapshot.paths, isEmpty);
      expect(snapshot.currentPath, isNull);
      expect(snapshot.currentIndex, 0);
      expect(snapshot.positionMs, 0);
      expect(snapshot.shuffle, isFalse);
      expect(snapshot.loopMode, 'off');
      expect(snapshot.speed, 1.0);
    });

    test('fromJson avec valeurs hors domaine : valeurs par défaut', () {
      final snapshot = SessionSnapshot.fromJson(const {
        'currentIndex': -2,
        'positionMs': -1,
        'loopMode': 'inconnu',
        'speed': 0,
      });

      expect(snapshot.currentIndex, 0);
      expect(snapshot.positionMs, 0);
      expect(snapshot.loopMode, 'off');
      expect(snapshot.speed, 1.0);
    });

    test('fromJson ignore les éléments non textuels de paths', () {
      final snapshot = SessionSnapshot.fromJson(const {
        'paths': ['/a.mp3', 1, null, '/b.mp3'],
      });

      expect(snapshot.paths, ['/a.mp3', '/b.mp3']);
    });

    test('fromJson accepte une vitesse entière', () {
      expect(SessionSnapshot.fromJson(const {'speed': 2}).speed, 2.0);
    });

    group('shuffleOrder', () {
      const shuffled = SessionSnapshot(
        paths: ['/a.mp3', '/b.mp3', '/c.mp3'],
        shuffle: true,
        shuffleOrder: [2, 0, 1],
      );

      test('toJson : absent sans ordre', () {
        expect(full.toJson().containsKey('shuffleOrder'), isFalse);
      });

      test('toJson : présent avec un ordre', () {
        expect(shuffled.toJson()['shuffleOrder'], [2, 0, 1]);
      });

      test('aller-retour toJson / fromJson', () {
        final restored = SessionSnapshot.fromJson(
          jsonDecode(jsonEncode(shuffled.toJson())) as Map<String, dynamic>,
        );

        expect(restored.shuffleOrder, [2, 0, 1]);
      });

      test('session existante sans la clé : null', () {
        expect(SessionSnapshot.fromJson(full.toJson()).shuffleOrder, isNull);
      });

      test("fromJson : ordre qui n'est pas une liste : null", () {
        final snapshot = SessionSnapshot.fromJson(const {
          'paths': ['/a.mp3'],
          'shuffleOrder': 'x',
        });

        expect(snapshot.shuffleOrder, isNull);
      });

      test('fromJson : ordre de mauvaise longueur : null', () {
        final snapshot = SessionSnapshot.fromJson(const {
          'paths': ['/a.mp3', '/b.mp3', '/c.mp3'],
          'shuffleOrder': [1, 0],
        });

        expect(snapshot.shuffleOrder, isNull);
      });

      test('fromJson : doublon ou index hors bornes : null', () {
        for (final order in [
          [0, 0, 1],
          [0, 1, 3],
          [0, 1, -1],
        ]) {
          final snapshot = SessionSnapshot.fromJson({
            'paths': const ['/a.mp3', '/b.mp3', '/c.mp3'],
            'shuffleOrder': order,
          });

          expect(snapshot.shuffleOrder, isNull, reason: '$order');
        }
      });

      test('fromJson : élément non entier : null', () {
        final snapshot = SessionSnapshot.fromJson(const {
          'paths': ['/a.mp3', '/b.mp3'],
          'shuffleOrder': [1, 'x'],
        });

        expect(snapshot.shuffleOrder, isNull);
      });
    });
  });

  group('PersistenceService', () {
    test('sans données : null', () async {
      expect(await PersistenceService.loadSession(), isNull);
    });

    test("saveSession / loadSession conservent l'ordre aléatoire", () async {
      const snapshot = SessionSnapshot(
        paths: ['/a.mp3', '/b.mp3', '/c.mp3'],
        shuffle: true,
        shuffleOrder: [1, 2, 0],
      );
      await PersistenceService.saveSession(snapshot);

      final loaded = await PersistenceService.loadSession();

      expect(loaded?.shuffleOrder, [1, 2, 0]);
    });

    test('aller-retour saveSession / loadSession', () async {
      await PersistenceService.saveSession(full);

      expectSame(await PersistenceService.loadSession(), full);
    });

    test('saveSession écrase la session précédente', () async {
      await PersistenceService.saveSession(full);
      await PersistenceService.saveSession(
        const SessionSnapshot(paths: ['/c.mp3']),
      );

      expectSame(
        await PersistenceService.loadSession(),
        const SessionSnapshot(paths: ['/c.mp3']),
      );
    });

    test('saveSession écrit une seule clé session_v2', () async {
      await PersistenceService.saveSession(full);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), {'session_v2'});
    });

    test('clear efface la session', () async {
      await PersistenceService.saveSession(full);

      await PersistenceService.clear();

      expect(await PersistenceService.loadSession(), isNull);
    });

    test('clear efface aussi les anciennes clés', () async {
      SharedPreferences.setMockInitialValues({
        'playlist_paths': '["/a.mp3"]',
        'current_index': 3,
        'current_path': '/a.mp3',
        'current_position_ms': 5000,
      });

      await PersistenceService.clear();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), isEmpty);
      expect(await PersistenceService.loadSession(), isNull);
    });

    test('clear est idempotent', () async {
      await PersistenceService.saveSession(full);
      await PersistenceService.clear();
      await PersistenceService.clear();

      expect(await PersistenceService.loadSession(), isNull);
    });

    group('session_v2 corrompue', () {
      const invalid = {
        'JSON corrompu': '{pas du json',
        'JSON valide mais pas un objet': '[1,2]',
        'chaîne vide': '',
      };

      invalid.forEach((name, raw) {
        test('$name -> null', () async {
          SharedPreferences.setMockInitialValues({'session_v2': raw});

          expect(await PersistenceService.loadSession(), isNull);
        });
      });

      test('ne retombe pas sur les anciennes clés', () async {
        SharedPreferences.setMockInitialValues({
          'session_v2': '{pas du json',
          'playlist_paths': '["/a.mp3"]',
        });

        expect(await PersistenceService.loadSession(), isNull);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.containsKey('playlist_paths'), isFalse);
      });
    });

    group('migration des anciennes clés', () {
      test(
        'construit le snapshot, écrit session_v2, supprime les clés',
        () async {
          SharedPreferences.setMockInitialValues({
            'playlist_paths': '["/a.mp3","/b.mp3"]',
            'current_index': 1,
            'current_path': '/b.mp3',
            'current_position_ms': 42000,
          });

          final session = await PersistenceService.loadSession();

          expectSame(
            session,
            const SessionSnapshot(
              paths: ['/a.mp3', '/b.mp3'],
              currentPath: '/b.mp3',
              currentIndex: 1,
              positionMs: 42000,
            ),
          );
          final prefs = await SharedPreferences.getInstance();
          for (final key in legacyKeys) {
            expect(prefs.containsKey(key), isFalse, reason: key);
          }
          expect(prefs.containsKey('session_v2'), isTrue);
          expectSame(await PersistenceService.loadSession(), session!);
        },
      );

      test('clés optionnelles absentes : valeurs par défaut', () async {
        SharedPreferences.setMockInitialValues({
          'playlist_paths': '["/a.mp3"]',
        });

        expectSame(
          await PersistenceService.loadSession(),
          const SessionSnapshot(paths: ['/a.mp3']),
        );
      });

      test('session_v2 présente : les anciennes clés sont ignorées', () async {
        await PersistenceService.saveSession(full);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('playlist_paths', '["/vieux.mp3"]');

        expectSame(await PersistenceService.loadSession(), full);
        expect(prefs.containsKey('playlist_paths'), isFalse);
      });

      test('sans chemins : null, session_v2 non créée', () async {
        SharedPreferences.setMockInitialValues({
          'playlist_paths': '[]',
          'current_index': 2,
        });

        expect(await PersistenceService.loadSession(), isNull);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getKeys(), isEmpty);
      });

      group('playlist_paths invalide', () {
        const invalid = {
          'JSON corrompu': '{pas du json',
          'JSON valide mais pas une liste': '{"a":1}',
          'liste de non-chaînes': '[1,2,3]',
          'chaîne vide': '',
        };

        invalid.forEach((name, raw) {
          test('$name -> null', () async {
            SharedPreferences.setMockInitialValues({'playlist_paths': raw});

            expect(await PersistenceService.loadSession(), isNull);
            final prefs = await SharedPreferences.getInstance();
            expect(prefs.getKeys(), isEmpty);
          });
        });
      });
    });
  });
}
