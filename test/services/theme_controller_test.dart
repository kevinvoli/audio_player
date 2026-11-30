import 'package:audio_player/services/theme_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    themeModeNotifier.value = ThemeMode.dark;
  });

  Future<SharedPreferences> prefs() => SharedPreferences.getInstance();

  group('loadThemeMode', () {
    test('rien de stocké : sombre', () async {
      await loadThemeMode();
      expect(themeModeNotifier.value, ThemeMode.dark);
    });

    for (final mode in ThemeMode.values) {
      test('reprend le mode stocké : ${mode.name}', () async {
        SharedPreferences.setMockInitialValues({'theme_mode': mode.name});
        themeModeNotifier.value = mode == ThemeMode.light
            ? ThemeMode.dark
            : ThemeMode.light;

        await loadThemeMode();

        expect(themeModeNotifier.value, mode);
      });
    }

    test('ancienne clé theme_dark à false : clair, migrée', () async {
      SharedPreferences.setMockInitialValues({'theme_dark': false});

      await loadThemeMode();

      expect(themeModeNotifier.value, ThemeMode.light);
      final p = await prefs();
      expect(p.getString('theme_mode'), 'light');
      expect(p.containsKey('theme_dark'), isFalse);
    });

    test('ancienne clé theme_dark à true : sombre, migrée', () async {
      SharedPreferences.setMockInitialValues({'theme_dark': true});
      themeModeNotifier.value = ThemeMode.light;

      await loadThemeMode();

      expect(themeModeNotifier.value, ThemeMode.dark);
      expect((await prefs()).getString('theme_mode'), 'dark');
    });

    test('nouvelle clé prioritaire sur l’ancienne', () async {
      SharedPreferences.setMockInitialValues({
        'theme_mode': 'system',
        'theme_dark': false,
      });

      await loadThemeMode();

      expect(themeModeNotifier.value, ThemeMode.system);
    });

    test('valeur stockée inconnue : ancienne clé ou défaut', () async {
      SharedPreferences.setMockInitialValues({'theme_mode': 'sepia'});

      await loadThemeMode();

      expect(themeModeNotifier.value, ThemeMode.dark);
    });
  });

  group('setThemeMode', () {
    for (final mode in ThemeMode.values) {
      test('${mode.name} : notifié et persisté', () async {
        await setThemeMode(mode);

        expect(themeModeNotifier.value, mode);
        expect((await prefs()).getString('theme_mode'), mode.name);
      });
    }

    test('supprime l’ancienne clé', () async {
      SharedPreferences.setMockInitialValues({'theme_dark': true});

      await setThemeMode(ThemeMode.system);

      expect((await prefs()).containsKey('theme_dark'), isFalse);
    });

    test('rechargé après redémarrage', () async {
      await setThemeMode(ThemeMode.system);
      themeModeNotifier.value = ThemeMode.dark;

      await loadThemeMode();

      expect(themeModeNotifier.value, ThemeMode.system);
    });
  });
}
