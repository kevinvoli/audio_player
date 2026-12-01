import 'package:audio_player/database/database_helper.dart';
import 'package:audio_player/learning/learning_settings.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/favorites_service.dart';
import 'package:audio_player/widget/nav_bar_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/database_fixture.dart';
import '../helpers/widget_harness.dart';

/// À appeler dans `setUp` : mode apprentissage désactivé, favoris vidés.
WidgetHarness createLearningNavHarness() {
  FavoritesService.resetCache();
  learningEnabled.value = false;
  return WidgetHarness();
}

/// À appeler dans `tearDown`.
Future<void> disposeLearningNav(WidgetHarness h) async {
  learningEnabled.value = false;
  await h.dispose();
  await DatabaseHelper.resetForTest();
}

/// Monte `NavBarWidget` sur un petit écran avec une base en mémoire ; charge
/// [songs] dans la file de [h] avant l'affichage s'il est fourni.
/// [onSystemExit] est appelé à chaque `SystemNavigator.pop`.
Future<void> pumpLearningNav(
  WidgetTester tester,
  WidgetHarness h, {
  List<Song>? songs,
  double textScale = 1,
  VoidCallback? onSystemExit,
}) async {
  useSmallScreen(tester);
  if (onSystemExit != null) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') onSystemExit();
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
  }
  await openInMemoryDatabase(tester);
  if (songs != null) await h.load(tester, songs);
  await pumpApp(tester, const NavBarWidget(), textScale: textScale);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  await settleArtwork(tester);
}

Future<void> setEnabled(WidgetTester tester, bool value) async {
  learningEnabled.value = value;
  await tester.pump();
}

Future<void> goToLearn(WidgetTester tester) async {
  await tester.tap(navLabel('Apprendre'));
  await tester.pump();
  expect(selectedTab(tester), 2);
}

int selectedTab(WidgetTester tester) =>
    tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

int tabCount(WidgetTester tester) =>
    tester.widgetList(find.byType(NavigationDestination)).length;

Finder navLabel(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

State pageState<T extends StatefulWidget>(WidgetTester tester) =>
    (tester.element(find.byType(T, skipOffstage: false)) as StatefulElement)
        .state;
