import 'package:audio_player/services/favorites_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

class _FailingStore extends SharedPreferencesStorePlatform {
  bool failWrites = false;
  final Map<String, Object> data = {};

  @override
  Future<bool> clear() async => true;

  @override
  Future<Map<String, Object>> getAll() async => Map.of(data);

  @override
  Future<bool> remove(String key) async => true;

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    if (failWrites) return false;
    data[key] = value;
    return true;
  }
}

Future<List<String>?> _stored() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getStringList('favorites');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FavoritesService.resetCache();
  });

  group('FavoritesService', () {
    test('état initial : vide', () async {
      expect(await FavoritesService.getAll(), isEmpty);
      expect(await FavoritesService.getAll(), isNot(contains('/a.mp3')));
    });

    test('toggle ajoute puis retire', () async {
      await FavoritesService.toggle('/a.mp3');
      expect(await FavoritesService.getAll(), contains('/a.mp3'));
      expect(await _stored(), ['/a.mp3']);

      await FavoritesService.toggle('/a.mp3');
      expect(await FavoritesService.getAll(), isNot(contains('/a.mp3')));
      expect(await _stored(), isEmpty);
    });

    test('charge les favoris existants depuis les préférences', () async {
      SharedPreferences.setMockInitialValues({
        'favorites': ['/x.mp3', '/y.mp3'],
      });
      FavoritesService.resetCache();

      expect(await FavoritesService.getAll(), {'/x.mp3', '/y.mp3'});
    });

    test(
      "getAll renvoie une copie : la modifier n'altère pas le cache",
      () async {
        await FavoritesService.toggle('/a.mp3');
        final copy = await FavoritesService.getAll();
        copy.clear();

        expect(await FavoritesService.getAll(), {'/a.mp3'});
      },
    );

    test(
      'toggles concurrents sans await (premier chargement) : aucune perte',
      () async {
        final f1 = FavoritesService.toggle('/a.mp3');
        final f2 = FavoritesService.toggle('/b.mp3');
        await Future.wait([f1, f2]);

        expect(await FavoritesService.getAll(), {'/a.mp3', '/b.mp3'});
        expect(await _stored(), unorderedEquals(['/a.mp3', '/b.mp3']));
      },
    );

    test(
      'dix toggles concurrents : aucune perte, persistance complète',
      () async {
        final paths = [for (var i = 0; i < 10; i++) '/p$i.mp3'];
        await Future.wait(paths.map(FavoritesService.toggle));

        expect(await FavoritesService.getAll(), paths.toSet());
        expect(await _stored(), unorderedEquals(paths));
      },
    );

    test('double toggle concurrent du même chemin : revient à vide', () async {
      await Future.wait([
        FavoritesService.toggle('/a.mp3'),
        FavoritesService.toggle('/a.mp3'),
      ]);

      expect(await FavoritesService.getAll(), isNot(contains('/a.mp3')));
      expect(await _stored(), isEmpty);
    });

    test(
      "échec d'écriture : le cache est rétabli (ajout puis retrait)",
      () async {
        final store = _FailingStore();
        SharedPreferencesStorePlatform.instance = store;
        SharedPreferences.resetStatic();
        FavoritesService.resetCache();

        await FavoritesService.toggle('/keep.mp3');
        expect(await FavoritesService.getAll(), {'/keep.mp3'});

        store.failWrites = true;
        await FavoritesService.toggle('/new.mp3');
        expect(await FavoritesService.getAll(), isNot(contains('/new.mp3')));

        await FavoritesService.toggle('/keep.mp3');
        expect(await FavoritesService.getAll(), contains('/keep.mp3'));
        expect(await FavoritesService.getAll(), {'/keep.mp3'});
      },
    );

    group('favorites (ValueListenable)', () {
      List<Set<String>> record() {
        final seen = <Set<String>>[];
        void listener() => seen.add(Set.of(FavoritesService.favorites.value));
        FavoritesService.favorites.addListener(listener);
        addTearDown(() => FavoritesService.favorites.removeListener(listener));
        return seen;
      }

      test('vide avant tout chargement', () {
        expect(FavoritesService.favorites.value, isEmpty);
      });

      test('publié après le chargement', () async {
        SharedPreferences.setMockInitialValues({
          'favorites': ['/x.mp3'],
        });
        FavoritesService.resetCache();

        await FavoritesService.getAll();

        expect(FavoritesService.favorites.value, {'/x.mp3'});
      });

      test('notifie à chaque toggle, ajout puis retrait', () async {
        await FavoritesService.getAll();
        final seen = record();

        await FavoritesService.toggle('/a.mp3');
        await FavoritesService.toggle('/a.mp3');

        expect(seen, [
          {'/a.mp3'},
          <String>{},
        ]);
      });

      test('la valeur publiée ne peut pas être modifiée', () async {
        await FavoritesService.toggle('/a.mp3');

        expect(
          () => FavoritesService.favorites.value.add('/b.mp3'),
          throwsUnsupportedError,
        );
      });

      test("échec d'écriture : le retour en arrière est publié", () async {
        final store = _FailingStore();
        SharedPreferencesStorePlatform.instance = store;
        SharedPreferences.resetStatic();
        FavoritesService.resetCache();
        await FavoritesService.toggle('/keep.mp3');
        final seen = record();

        store.failWrites = true;
        await FavoritesService.toggle('/new.mp3');

        expect(seen, [
          {'/keep.mp3', '/new.mp3'},
          {'/keep.mp3'},
        ]);
        expect(FavoritesService.favorites.value, {'/keep.mp3'});
      });
    });

    test('rechargement après resetCache : relit les préférences', () async {
      await FavoritesService.toggle('/a.mp3');
      FavoritesService.resetCache();

      expect(await FavoritesService.getAll(), {'/a.mp3'});
    });
  });
}
