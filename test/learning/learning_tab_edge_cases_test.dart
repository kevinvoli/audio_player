import 'package:audio_player/learning/learning_settings.dart';
import 'package:audio_player/learning/pages/learn_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/player_harness.dart';
import '../helpers/widget_harness.dart';
import 'learning_nav_harness.dart';

void main() {
  late WidgetHarness h;

  setUpAll(registerAudioFallbacks);

  setUp(() => h = createLearningNavHarness());

  tearDown(() => disposeLearningNav(h));

  testWidgets('réactiver après un retour forcé reste sur la Bibliothèque', (
    tester,
  ) async {
    learningEnabled.value = true;
    await pumpLearningNav(tester, h);
    await goToLearn(tester);

    await setEnabled(tester, false);
    await setEnabled(tester, true);

    expect(tester.takeException(), isNull);
    expect(tabCount(tester), 3);
    expect(selectedTab(tester), 0);
    expect(find.byType(LearnPage), findsNothing);
  });

  testWidgets('bascules multiples dans la même image : état cohérent', (
    tester,
  ) async {
    learningEnabled.value = true;
    await pumpLearningNav(tester, h);
    await goToLearn(tester);

    learningEnabled.value = false;
    learningEnabled.value = true;
    learningEnabled.value = false;
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(tabCount(tester), 2);
    expect(selectedTab(tester), 0);

    learningEnabled.value = true;
    learningEnabled.value = false;
    learningEnabled.value = true;
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(tabCount(tester), 3);
    expect(selectedTab(tester), lessThan(3));
  });

  testWidgets('bascules répétées : jamais plus de trois onglets, aucune '
      'exception', (tester) async {
    await pumpLearningNav(tester, h);

    for (var i = 0; i < 10; i++) {
      await setEnabled(tester, i.isEven);
      expect(tabCount(tester), i.isEven ? 3 : 2);
      if (i.isEven) await goToLearn(tester);
    }

    expect(tester.takeException(), isNull);
    expect(selectedTab(tester), 0);
    expect(find.byType(LearnPage, skipOffstage: false), findsNothing);
  });

  testWidgets('relecture des préférences après l\'affichage : onglet ajouté '
      'puis retiré', (tester) async {
    await pumpLearningNav(tester, h);
    expect(tabCount(tester), 2);

    SharedPreferences.setMockInitialValues({'learning_enabled': true});
    await tester.runAsync(loadLearningSettings);
    await tester.pump();
    expect(tabCount(tester), 3);
    await goToLearn(tester);

    SharedPreferences.setMockInitialValues({'learning_enabled': false});
    await tester.runAsync(loadLearningSettings);
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(tabCount(tester), 2);
    expect(selectedTab(tester), 0);
  });
}
