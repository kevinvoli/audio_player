import 'package:audio_player/learning/learning_settings.dart';
import 'package:audio_player/learning/pages/learn_page.dart';
import 'package:audio_player/pages/library_page.dart';
import 'package:audio_player/pages/playlists_page.dart';
import 'package:audio_player/widget/mini_player_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../factories/song_factory.dart';
import '../helpers/player_harness.dart';
import '../helpers/widget_harness.dart';
import 'learning_nav_harness.dart';

void main() {
  late WidgetHarness h;

  setUpAll(registerAudioFallbacks);

  setUp(() => h = createLearningNavHarness());

  tearDown(() => disposeLearningNav(h));

  Future<void> openThemeMenu(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Thème'));
    await tester.pumpAndSettle();
  }

  testWidgets('mode désactivé : deux onglets, pas d\'Apprendre', (
    tester,
  ) async {
    await pumpLearningNav(tester, h);

    expect(tabCount(tester), 2);
    expect(navLabel('Apprendre'), findsNothing);
    expect(find.byType(LearnPage, skipOffstage: false), findsNothing);
  });

  testWidgets('mode activé : Apprendre en troisième et dernière position', (
    tester,
  ) async {
    learningEnabled.value = true;
    await pumpLearningNav(tester, h);

    expect(tabCount(tester), 3);
    final labels = tester
        .widgetList<NavigationDestination>(find.byType(NavigationDestination))
        .map((d) => d.label)
        .toList();
    expect(labels, ['Bibliothèque', 'Playlists', 'Apprendre']);
    expect(find.byIcon(Icons.school_outlined), findsOneWidget);
    expect(selectedTab(tester), 0);

    await goToLearn(tester);

    expect(find.byType(LearnPage), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(LearnPage),
        matching: find.text('Apprendre'),
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.school), findsOneWidget);
  });

  testWidgets('passage dynamique 2 -> 3 -> 2 onglets', (tester) async {
    await pumpLearningNav(tester, h);
    expect(tabCount(tester), 2);

    await setEnabled(tester, true);
    expect(tabCount(tester), 3);
    expect(navLabel('Apprendre'), findsOneWidget);

    await setEnabled(tester, false);
    expect(tabCount(tester), 2);
    expect(navLabel('Apprendre'), findsNothing);
    expect(find.byType(LearnPage, skipOffstage: false), findsNothing);
  });

  testWidgets(
    'désactiver depuis Apprendre revient à la Bibliothèque sans exception',
    (tester) async {
      var systemExits = 0;
      learningEnabled.value = true;
      await pumpLearningNav(
        tester,
        h,
        songs: buildSongs(3),
        onSystemExit: () => systemExits++,
      );
      await goToLearn(tester);
      expect(find.byType(MiniPlayerWidget), findsOneWidget);

      await setEnabled(tester, false);

      expect(tester.takeException(), isNull);
      expect(selectedTab(tester), 0);
      expect(tabCount(tester), 2);
      expect(find.byType(LibraryPage), findsOneWidget);
      expect(find.byType(LearnPage, skipOffstage: false), findsNothing);
      expect(find.byType(MiniPlayerWidget), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(systemExits, 1);
    },
  );

  testWidgets('Retour depuis Apprendre revient à la Bibliothèque', (
    tester,
  ) async {
    var systemExits = 0;
    learningEnabled.value = true;
    await pumpLearningNav(tester, h, onSystemExit: () => systemExits++);
    await goToLearn(tester);

    await tester.binding.handlePopRoute();
    await tester.pump();

    expect(selectedTab(tester), 0);
    expect(systemExits, 0);
  });

  testWidgets('l\'onglet Playlists reste sélectionné quand Apprendre apparaît '
      'puis disparaît', (tester) async {
    await pumpLearningNav(tester, h);
    await tester.tap(navLabel('Playlists'));
    await tester.pump();
    expect(selectedTab(tester), 1);

    await setEnabled(tester, true);
    expect(selectedTab(tester), 1);
    expect(find.byType(PlaylistsPage), findsOneWidget);

    await setEnabled(tester, false);
    expect(selectedTab(tester), 1);
    expect(find.byType(PlaylistsPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('les pages Bibliothèque et Playlists ne sont pas recréées', (
    tester,
  ) async {
    await pumpLearningNav(tester, h);
    final libraryState = pageState<LibraryPage>(tester);
    final playlistsState = pageState<PlaylistsPage>(tester);

    await setEnabled(tester, true);
    expect(pageState<LibraryPage>(tester), same(libraryState));
    expect(pageState<PlaylistsPage>(tester), same(playlistsState));

    await goToLearn(tester);
    await setEnabled(tester, false);
    expect(pageState<LibraryPage>(tester), same(libraryState));
    expect(pageState<PlaylistsPage>(tester), same(playlistsState));
  });

  testWidgets('le menu du thème bascule le mode et le persiste', (
    tester,
  ) async {
    await pumpLearningNav(tester, h);
    expect(tabCount(tester), 2);

    await openThemeMenu(tester);
    expect(find.text('Mode apprentissage'), findsOneWidget);
    await tester.tap(find.text('Mode apprentissage'));
    await tester.pumpAndSettle();

    expect(learningEnabled.value, isTrue);
    expect(tabCount(tester), 3);
    expect(
      (await SharedPreferences.getInstance()).getBool('learning_enabled'),
      isTrue,
    );

    await openThemeMenu(tester);
    await tester.tap(find.text('Mode apprentissage'));
    await tester.pumpAndSettle();

    expect(learningEnabled.value, isFalse);
    expect(tabCount(tester), 2);
    expect(
      (await SharedPreferences.getInstance()).getBool('learning_enabled'),
      isFalse,
    );
  });

  testWidgets('le menu de la page Apprendre désactive le mode', (tester) async {
    learningEnabled.value = true;
    await pumpLearningNav(tester, h);
    await goToLearn(tester);

    await openThemeMenu(tester);
    await tester.tap(find.text('Mode apprentissage'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(learningEnabled.value, isFalse);
    expect(tabCount(tester), 2);
    expect(selectedTab(tester), 0);
    expect(find.byType(LibraryPage), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance()).getBool('learning_enabled'),
      isFalse,
    );
  });

  testWidgets('l\'interrupteur annonce son état', (tester) async {
    final handle = tester.ensureSemantics();
    learningEnabled.value = true;
    await pumpLearningNav(tester, h);
    await openThemeMenu(tester);

    final data = tester
        .getSemantics(find.text('Mode apprentissage'))
        .getSemanticsData();

    expect(data.flagsCollection.isToggled, isTrue);
    handle.dispose();
  });

  testWidgets('grand texte : l\'item du menu s\'affiche sans débordement', (
    tester,
  ) async {
    await pumpLearningNav(tester, h, textScale: 2);
    await openThemeMenu(tester);

    expect(find.text('Mode apprentissage'), findsOneWidget);
    expect(find.textContaining('Aucune donnée'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
