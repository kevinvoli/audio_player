import 'dart:async';

import 'package:audio_player/learning/learning_services.dart';
import 'package:audio_player/learning/pages/study_page.dart';
import 'package:audio_player/model/ab_loop.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/theme/app_theme.dart';
import 'package:audio_player/utils/lrc_parser.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import '../helpers/widget_harness.dart';
import 'fake_learning_player_bridge.dart';

Duration ms(int value) => Duration(milliseconds: value);

List<LrcLine> lines(String prefix, int count) => [
  for (var i = 0; i < count; i++)
    LrcLine(timestamp: ms(i * 4000), text: '$prefix $i'),
];

Song songWith(List<LrcLine>? lyrics, {String path = 'a.mp3'}) => Song(
  path: path,
  title: 'Mon titre',
  durationMs: (lyrics?.length ?? 4) * 4000,
  lyrics: lyrics,
);

/// Magasin dont la lecture reste en attente tant que [_gate] n'est pas levé.
class _GatedStore extends SharedPreferencesStorePlatform {
  _GatedStore(this._gate);

  final Future<void> _gate;

  @override
  Future<bool> clear() async => true;

  @override
  Future<Map<String, Object>> getAll() async {
    await _gate;
    return <String, Object>{};
  }

  @override
  Future<bool> remove(String key) async => true;

  @override
  Future<bool> setValue(String valueType, String key, Object value) async =>
      true;
}

void main() {
  late FakeLearningPlayerBridge bridge;

  void useBridge(Song song) {
    bridge = FakeLearningPlayerBridge(song: song);
    LearningServices.debugOverride = LearningServices.withDefaults(
      playerBridge: bridge,
    );
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    useBridge(songWith(lines('Phrase', 4)));
  });

  tearDown(() async {
    LearningServices.debugOverride = null;
    await bridge.close();
  });

  Future<void> openPage(
    WidgetTester tester, {
    double textScale = 1,
    bool disableAnimations = false,
    ThemeData? theme,
  }) async {
    useSmallScreen(tester);
    await pumpApp(
      tester,
      const StudyPage(),
      textScale: textScale,
      disableAnimations: disableAnimations,
      theme: theme,
    );
    await tester.runAsync(pumpEventQueue);
    await tester.pump();
  }

  Future<void> at(WidgetTester tester, int positionMs) async {
    bridge.emitPosition(ms(positionMs));
    await tester.pump();
  }

  Future<void> tapTooltip(WidgetTester tester, String message) async {
    final target = find.byTooltip(message);
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pump();
  }

  Future<void> openSettings(WidgetTester tester) async {
    await tapTooltip(tester, "Réglages de l'étude");
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> tapChip(WidgetTester tester, String label) async {
    final chip = find.widgetWithText(ChoiceChip, label);
    await tester.ensureVisible(chip);
    await tester.pump();
    await tester.tap(chip);
    await tester.pump();
  }

  bool isBold(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style?.fontWeight == FontWeight.bold;

  group('liste et navigation', () {
    testWidgets('affiche les phrases et suit la position', (tester) async {
      await openPage(tester);
      await at(tester, 5000);

      for (var i = 0; i < 4; i++) {
        expect(find.text('Phrase $i'), findsOneWidget);
      }
      expect(find.text('Mon titre'), findsOneWidget);
      expect(find.text('Phrase 2/4'), findsOneWidget);
      expect(isBold(tester, 'Phrase 1'), isTrue);
      expect(isBold(tester, 'Phrase 0'), isFalse);
      expect(bridge.calls, contains('clearAbLoop'));
    });

    testWidgets('suivant, précédent et rejouer déplacent la lecture', (
      tester,
    ) async {
      await openPage(tester);
      await at(tester, 5000);

      await tapTooltip(tester, 'Phrase suivante');
      expect(bridge.seeks.last, ms(8000));
      expect(find.text('Phrase 3/4'), findsOneWidget);

      await tapTooltip(tester, 'Phrase précédente');
      expect(bridge.seeks.last, ms(4000));

      await tapTooltip(tester, 'Phrase précédente');
      expect(bridge.seeks.last, Duration.zero);

      await tapTooltip(tester, 'Phrase suivante');
      await tapTooltip(tester, 'Rejouer la phrase');
      expect(bridge.seeks.last, ms(4000));
      expect(bridge.calls.last, 'play');
    });

    testWidgets('toucher une ligne y saute', (tester) async {
      await openPage(tester);
      await at(tester, 1000);

      await tester.tap(find.text('Phrase 3'));
      await tester.pump();

      expect(bridge.seeks.last, ms(12000));
      expect(find.text('Phrase 4/4'), findsOneWidget);
      expect(isBold(tester, 'Phrase 3'), isTrue);
    });

    testWidgets('lecture et pause pilotent le pont', (tester) async {
      await openPage(tester);
      await at(tester, 1000);

      await tapTooltip(tester, 'Pause');
      expect(bridge.calls.last, 'pause');
      expect(find.byTooltip('Lecture'), findsOneWidget);

      await tapTooltip(tester, 'Lecture');
      expect(bridge.calls.last, 'play');
      expect(find.byTooltip('Pause'), findsOneWidget);
    });
  });

  group('réglages', () {
    testWidgets('le choix des passages n\'apparaît qu\'en mode Répéter', (
      tester,
    ) async {
      await openPage(tester);
      await at(tester, 1000);
      await openSettings(tester);

      expect(find.text('Nombre de passages par phrase'), findsNothing);
      expect(find.text('Sans fin'), findsNothing);

      await tapChip(tester, 'Répéter');
      expect(find.text('Nombre de passages par phrase'), findsOneWidget);
      for (final label in ['1 passage', '2 passages', '3 passages']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('Sans fin'), findsOneWidget);

      await tapChip(tester, 'Continu');
      expect(find.text('Sans fin'), findsNothing);
    });

    testWidgets('mode Répéter : indicateur de passage', (tester) async {
      await openPage(tester);
      await at(tester, 1000);
      expect(find.textContaining('Passage'), findsNothing);

      await openSettings(tester);
      await tapChip(tester, 'Répéter');
      expect(find.text('Passage 1/2'), findsOneWidget);

      await tapChip(tester, '3 passages');
      expect(find.text('Passage 1/3'), findsOneWidget);

      await tapChip(tester, 'Sans fin');
      expect(find.text('Passage 1/∞'), findsOneWidget);
    });

    testWidgets('Pause après chaque phrase : le pont est mis en pause', (
      tester,
    ) async {
      await openPage(tester);
      await at(tester, 1000);
      await openSettings(tester);
      await tapChip(tester, 'Pause après chaque phrase');
      bridge.calls.clear();

      await at(tester, 4000);

      expect(bridge.calls, contains('pause'));
    });

    testWidgets('le silence de reprise se choisit', (tester) async {
      await openPage(tester);
      await at(tester, 1000);
      await openSettings(tester);

      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Aucun'))
            .selected,
        isTrue,
      );
      await tapChip(tester, 'Durée de la phrase ×1,5');

      expect(
        tester
            .widget<ChoiceChip>(
              find.widgetWithText(ChoiceChip, 'Durée de la phrase ×1,5'),
            )
            .selected,
        isTrue,
      );
    });

    testWidgets('le mode est conservé après un changement de décalage', (
      tester,
    ) async {
      await openPage(tester);
      await at(tester, 1000);
      await openSettings(tester);
      await tapChip(tester, 'Répéter');

      await tapTooltip(tester, 'Décalage +50 ms');

      expect(find.text('Passage 1/2'), findsOneWidget);
    });
  });

  group('vitesse', () {
    testWidgets('choisir une vitesse l\'applique au pont', (tester) async {
      await openPage(tester);
      await openSettings(tester);

      await tapChip(tester, '0,8×');

      expect(bridge.speedCalls, [0.8]);
      expect(bridge.speed, 0.8);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '0,8×'))
            .selected,
        isTrue,
      );
    });

    testWidgets('vitesse hors liste : aucune puce sélectionnée', (
      tester,
    ) async {
      bridge.setSpeedValue(1.1);
      await openPage(tester);
      await openSettings(tester);

      final selected = tester
          .widgetList<ChoiceChip>(find.byType(ChoiceChip))
          .where((chip) => chip.selected);
      final speedLabels = {'0,6×', '1×', '1,25×', '0,95×'};
      expect(
        selected.where((c) => speedLabels.contains((c.label as Text).data)),
        isEmpty,
      );
    });

    testWidgets('fermer l\'écran restaure la vitesse mémorisée', (
      tester,
    ) async {
      bridge.setSpeedValue(1.25);
      await openPage(tester);
      await openSettings(tester);
      await tapChip(tester, '0,7×');
      expect(bridge.speed, 0.7);

      await pumpApp(tester, const SizedBox());

      expect(bridge.speed, 1.25);
      expect(bridge.speedCalls, [0.7, 1.25]);
    });

    testWidgets('vitesse inchangée : rien n\'est restauré, aucune pause', (
      tester,
    ) async {
      await openPage(tester);
      await at(tester, 1000);
      bridge.calls.clear();

      await pumpApp(tester, const SizedBox());

      expect(bridge.speedCalls, isEmpty);
      expect(bridge.calls, isNot(contains('pause')));
      expect(bridge.calls, isNot(contains('play')));
    });
  });

  group('décalage', () {
    testWidgets('boutons : valeur affichée, bornes et persistance', (
      tester,
    ) async {
      await openPage(tester);
      await openSettings(tester);
      expect(find.text('0 ms'), findsOneWidget);

      for (var i = 0; i < 3; i++) {
        await tapTooltip(tester, 'Décalage +50 ms');
      }
      expect(find.text('+150 ms'), findsOneWidget);
      var prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('learning_segment_offsets'), '{"a.mp3":150}');

      for (var i = 0; i < 20; i++) {
        await tapTooltip(tester, 'Décalage −50 ms');
      }
      expect(find.text('−500 ms'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.remove))
            .onPressed,
        isNull,
      );

      await tester.tap(find.text('Remise à zéro'));
      await tester.pump();
      expect(find.text('0 ms'), findsOneWidget);
      prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('learning_segment_offsets'), isFalse);
    });

    testWidgets('relance l\'étude active sur le même segment, décalée', (
      tester,
    ) async {
      await openPage(tester);
      await at(tester, 5000);
      await openSettings(tester);

      await tapTooltip(tester, 'Décalage +50 ms');

      expect(bridge.seeks.last, ms(4050));
      expect(find.text('Phrase 2/4'), findsOneWidget);
    });

    testWidgets('décalage enregistré : appliqué à l\'ouverture', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'learning_segment_offsets': '{"a.mp3":200}',
      });
      await openPage(tester);
      await at(tester, 1000);

      await tester.tap(find.text('Phrase 2'));
      await tester.pump();

      expect(bridge.seeks.last, ms(8200));
    });

    testWidgets('décalage d\'un autre morceau : ignoré', (tester) async {
      SharedPreferences.setMockInitialValues({
        'learning_segment_offsets': '{"autre.mp3":200}',
      });
      await openPage(tester);
      await at(tester, 1000);

      await tester.tap(find.text('Phrase 2'));
      await tester.pump();

      expect(bridge.seeks.last, ms(8000));
    });
  });

  group('sans paroles', () {
    testWidgets('message, renvoi au marquage manuel, aucune commande', (
      tester,
    ) async {
      useBridge(songWith(null));
      await openPage(tester);

      expect(find.text('Pas de paroles synchronisées'), findsOneWidget);
      expect(find.textContaining('marquage'), findsOneWidget);
      expect(find.textContaining('Android 11'), findsOneWidget);
      expect(find.byTooltip('Phrase suivante'), findsNothing);
      expect(find.byTooltip("Réglages de l'étude"), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('aucun morceau courant : message dédié', (tester) async {
      await openPage(tester);

      bridge.emitSong(null);
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
      await tester.pump();

      expect(find.text('Aucun morceau en cours'), findsOneWidget);
      expect(find.text('Pas de paroles synchronisées'), findsNothing);
      expect(find.byTooltip("Réglages de l'étude"), findsNothing);
    });

    testWidgets('paroles vides : même message', (tester) async {
      useBridge(songWith([const LrcLine(timestamp: Duration.zero, text: ' ')]));
      await openPage(tester);

      expect(find.text('Pas de paroles synchronisées'), findsOneWidget);
    });
  });

  group('étude arrêtée', () {
    testWidgets('boucle A-B : message et reprise sur la dernière phrase', (
      tester,
    ) async {
      await openPage(tester);
      await at(tester, 5000);
      expect(find.text('Étude arrêtée'), findsNothing);

      bridge.setAbLoop(const AbLoop(start: Duration(seconds: 1)));
      await tester.pump();

      expect(find.text('Étude arrêtée'), findsOneWidget);
      expect(find.byTooltip('Phrase suivante'), findsNothing);

      bridge.setAbLoop(null);
      await tester.tap(find.text("Reprendre l'étude"));
      await tester.pump();

      expect(find.text('Étude arrêtée'), findsNothing);
      expect(bridge.seeks.last, ms(4000));
      expect(find.text('Phrase 2/4'), findsOneWidget);
    });

    testWidgets('toucher une ligne relance l\'étude à cet endroit', (
      tester,
    ) async {
      await openPage(tester);
      await at(tester, 1000);
      bridge.setAbLoop(const AbLoop(start: Duration(seconds: 1)));
      await tester.pump();
      bridge.setAbLoop(null);

      await tester.tap(find.text('Phrase 3'));
      await tester.pump();

      expect(find.text('Étude arrêtée'), findsNothing);
      expect(bridge.seeks.last, ms(12000));
      expect(find.text('Phrase 4/4'), findsOneWidget);
    });

    testWidgets('changement de morceau : nouvelle liste, étude arrêtée', (
      tester,
    ) async {
      await openPage(tester);
      await at(tester, 1000);

      bridge.emitSong(songWith(lines('Autre', 3), path: 'b.mp3'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Phrase 0'), findsNothing);
      expect(find.text('Autre 0'), findsOneWidget);
      expect(find.text('Étude arrêtée'), findsOneWidget);

      await tester.tap(find.text("Reprendre l'étude"));
      await tester.pump();
      expect(find.text('Étude arrêtée'), findsNothing);
      expect(find.text('Étude en cours'), findsOneWidget);
    });

    testWidgets('A puis B puis A pendant la lecture du décalage : liste de A', (
      tester,
    ) async {
      await openPage(tester);
      await at(tester, 1000);
      final gate = Completer<void>();
      SharedPreferencesStorePlatform.instance = _GatedStore(gate.future);
      SharedPreferences.resetStatic();

      bridge.emitSong(songWith(lines('Autre', 3), path: 'b.mp3'));
      await tester.pump();
      bridge.emitSong(songWith(lines('Phrase', 4)));
      await tester.pump();
      gate.complete();
      await tester.pump();
      await tester.pump();

      expect(find.text('Autre 0'), findsNothing);
      for (var i = 0; i < 4; i++) {
        expect(find.text('Phrase $i'), findsOneWidget);
      }
      expect(find.text('Étude arrêtée'), findsOneWidget);
    });

    testWidgets('durée du morceau reçu, pas celle du précédent', (
      tester,
    ) async {
      await openPage(tester);
      bridge.setDuration(const Duration(seconds: 100));

      bridge.emitSong(
        Song(
          path: 'b.mp3',
          durationMs: 5000,
          lyrics: [
            const LrcLine(timestamp: Duration.zero, text: 'Un'),
            LrcLine(timestamp: ms(3000), text: 'Deux'),
          ],
        ),
      );
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text("Reprendre l'étude"));
      await tester.pump();
      await at(tester, 4000);
      await openSettings(tester);
      await tapChip(tester, 'Pause après chaque phrase');
      bridge.calls.clear();

      await at(tester, 4800);

      expect(bridge.calls, contains('pause'));
    });

    testWidgets('changement vers un morceau sans paroles', (tester) async {
      await openPage(tester);

      bridge.emitSong(songWith(null, path: 'b.mp3'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Pas de paroles synchronisées'), findsOneWidget);
    });
  });

  group('accessibilité', () {
    testWidgets('phrase courante annoncée par une région vive', (tester) async {
      final handle = tester.ensureSemantics();
      await openPage(tester);
      await at(tester, 5000);

      final data = tester
          .getSemantics(find.bySemanticsLabel('Phrase 2 sur 4 : Phrase 1'))
          .getSemanticsData();

      // ignore: deprecated_member_use
      expect(data.hasFlag(SemanticsFlag.isLiveRegion), isTrue);
      handle.dispose();
    });

    testWidgets('passage annoncé en mode Répéter', (tester) async {
      final handle = tester.ensureSemantics();
      await openPage(tester);
      await at(tester, 1000);
      await openSettings(tester);
      await tapChip(tester, 'Répéter');
      await tapChip(tester, 'Sans fin');
      Navigator.of(tester.element(find.byType(StudyPage))).pop();
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel('Passage 1, répétition sans fin'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('la ligne courante est marquée sélectionnée', (tester) async {
      final handle = tester.ensureSemantics();
      await openPage(tester);
      await at(tester, 5000);

      final data = tester
          .getSemantics(find.widgetWithText(InkWell, 'Phrase 1'))
          .getSemanticsData();

      // ignore: deprecated_member_use
      expect(data.hasFlag(SemanticsFlag.isSelected), isTrue);
      handle.dispose();
    });

    for (final MapEntry(key: name, value: theme) in {
      'clair': AppTheme.light(),
      'sombre': AppTheme.dark(),
    }.entries) {
      testWidgets('guidelines, thème $name : étude active', (tester) async {
        final handle = tester.ensureSemantics();
        await openPage(tester, theme: theme);
        await at(tester, 5000);

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });

      testWidgets('guidelines, thème $name : étude arrêtée', (tester) async {
        final handle = tester.ensureSemantics();
        await openPage(tester, theme: theme);
        await at(tester, 5000);
        bridge.setAbLoop(const AbLoop(start: Duration(seconds: 1)));
        await tester.pump();

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });

      testWidgets('guidelines, thème $name : réglages', (tester) async {
        final handle = tester.ensureSemantics();
        await openPage(tester, theme: theme);
        await at(tester, 1000);
        await openSettings(tester);
        await tapChip(tester, 'Répéter');

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });

      testWidgets('guidelines, thème $name : sans paroles', (tester) async {
        final handle = tester.ensureSemantics();
        useBridge(songWith(null));
        await openPage(tester, theme: theme);

        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });
    }

    testWidgets('texte à 200 % : aucun débordement', (tester) async {
      await openPage(tester, textScale: 2);
      await at(tester, 5000);
      expect(tester.takeException(), isNull);

      await openSettings(tester);
      await tapChip(tester, 'Répéter');
      expect(tester.takeException(), isNull);
    });
  });

  group('mouvement réduit', () {
    setUp(() => useBridge(songWith(lines('Phrase', 40))));

    double scrollOffset(WidgetTester tester) =>
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;

    testWidgets('animations désactivées : défilement immédiat', (tester) async {
      await openPage(tester, disableAnimations: true);

      await at(tester, 30 * 4000);

      expect(scrollOffset(tester), greaterThan(0));
    });

    testWidgets('animations actives : défilement animé', (tester) async {
      await openPage(tester);

      await at(tester, 30 * 4000);

      expect(scrollOffset(tester), 0);
      expect(tester.hasRunningAnimations, isTrue);

      await tester.pumpAndSettle();
      expect(scrollOffset(tester), greaterThan(0));
    });
  });

  testWidgets('démontage : plus d\'abonnement actif', (tester) async {
    await openPage(tester);
    await at(tester, 1000);

    await pumpApp(tester, const SizedBox());
    bridge.emitPosition(ms(5000));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}
