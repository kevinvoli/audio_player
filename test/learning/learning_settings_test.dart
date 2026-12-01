import 'package:audio_player/learning/learning_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void resetNotifiers() {
    learningEnabled.value = false;
    learningTargetLang.value = 'en';
    learningUiLang.value = 'fr';
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    resetNotifiers();
  });

  tearDown(resetNotifiers);

  Future<SharedPreferences> prefs() => SharedPreferences.getInstance();

  group('valeurs par défaut', () {
    test('avant tout chargement', () {
      expect(learningEnabled.value, isFalse);
      expect(learningTargetLang.value, 'en');
      expect(learningUiLang.value, 'fr');
    });

    test(
      'rien de stocké : mode désactivé, anglais cible, interface française',
      () async {
        learningEnabled.value = true;
        learningTargetLang.value = 'es';
        learningUiLang.value = 'en';

        await loadLearningSettings();

        expect(learningEnabled.value, isFalse);
        expect(learningTargetLang.value, 'en');
        expect(learningUiLang.value, 'fr');
      },
    );
  });

  group('loadLearningSettings', () {
    test('reprend les valeurs stockées', () async {
      SharedPreferences.setMockInitialValues({
        'learning_enabled': true,
        'learning_target_lang': 'es',
        'learning_ui_lang': 'en',
      });

      await loadLearningSettings();

      expect(learningEnabled.value, isTrue);
      expect(learningTargetLang.value, 'es');
      expect(learningUiLang.value, 'en');
    });

    test('un réglage partiel complète avec les défauts', () async {
      SharedPreferences.setMockInitialValues({'learning_enabled': true});

      await loadLearningSettings();

      expect(learningEnabled.value, isTrue);
      expect(learningTargetLang.value, 'en');
      expect(learningUiLang.value, 'fr');
    });
  });

  group('setLearningEnabled', () {
    for (final enabled in [true, false]) {
      test('$enabled : notifié et persisté', () async {
        learningEnabled.value = !enabled;
        var notifications = 0;
        learningEnabled.addListener(() => notifications++);

        await setLearningEnabled(enabled);

        expect(learningEnabled.value, enabled);
        expect(notifications, 1);
        expect((await prefs()).getBool('learning_enabled'), enabled);
      });
    }

    test('rechargé après redémarrage', () async {
      await setLearningEnabled(true);
      learningEnabled.value = false;

      await loadLearningSettings();

      expect(learningEnabled.value, isTrue);
    });
  });
}
