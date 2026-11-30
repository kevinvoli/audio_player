import 'package:audio_player/pages/equalizer_page.dart';
import 'package:audio_player/pages/player_screen.dart';
import 'package:audio_player/services/equalizer_service.dart';
import 'package:audio_player/theme/app_theme.dart';
import 'package:audio_player/widget/playback_options/playback_options_button.dart';
import 'package:audio_player/widget/playback_options_sheet.dart';
import 'package:audio_player/widget/player/player_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../factories/song_factory.dart';
import '../helpers/equalizer_fixture.dart';
import '../helpers/player_harness.dart';
import '../helpers/widget_harness.dart';

Finder _button(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
);

void main() {
  late WidgetHarness h;

  setUpAll(registerAudioFallbacks);

  setUp(() {
    h = WidgetHarness(
      duration: const Duration(minutes: 3, seconds: 45),
      position: const Duration(seconds: 10),
    );
  });

  tearDown(() => h.dispose());

  Future<void> pumpSheet(
    WidgetTester tester, {
    EqualizerService? equalizer,
    ThemeData? theme,
  }) async {
    useSmallScreen(tester);
    await pumpApp(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: PlaybackOptionsSheet(equalizer: equalizer),
        ),
      ),
      theme: theme,
    );
  }

  final androidEqualizer = EqualizerService.forTesting(isAndroid: true);
  final otherEqualizer = EqualizerService.forTesting(isAndroid: false);

  group('sections', () {
    testWidgets('quatre sections sur Android', (tester) async {
      await pumpSheet(tester, equalizer: androidEqualizer);

      for (final title in [
        'Vitesse de lecture',
        'Minuterie de mise en veille',
        'Boucle A-B',
        'Égaliseur',
      ]) {
        expect(find.text(title), findsOneWidget, reason: title);
      }
    });

    testWidgets("l'égaliseur est absent hors Android", (tester) async {
      await pumpSheet(tester, equalizer: otherEqualizer);

      expect(find.text('Égaliseur'), findsNothing);
      expect(find.text("Ouvrir l'égaliseur"), findsNothing);
      expect(find.text('Vitesse de lecture'), findsOneWidget);
      expect(find.text('Minuterie de mise en veille'), findsOneWidget);
      expect(find.text('Boucle A-B'), findsOneWidget);
    });

    testWidgets('les titres sont annoncés comme en-têtes', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpSheet(tester, equalizer: androidEqualizer);

      expect(
        tester.getSemantics(find.text('Boucle A-B')),
        matchesSemantics(label: 'Boucle A-B', isHeader: true),
      );
      handle.dispose();
    });
  });

  group('vitesse', () {
    testWidgets('de 0,5× à 2×, 1× sélectionné par défaut', (tester) async {
      await pumpSheet(tester, equalizer: otherEqualizer);

      for (final label in ['0,5×', '0,75×', '1×', '1,25×', '1,5×', '2×']) {
        expect(find.widgetWithText(ChoiceChip, label), findsOneWidget);
      }
      final selected = tester
          .widgetList<ChoiceChip>(find.byType(ChoiceChip))
          .where((chip) => chip.selected)
          .map((chip) => (chip.label as Text).data);
      expect(selected, ['1×']);
    });

    testWidgets('choisir une vitesse la applique', (tester) async {
      await pumpSheet(tester, equalizer: otherEqualizer);

      await tester.tap(find.text('1,5×'));
      await tester.pump();

      verify(() => h.player.setSpeed(1.5)).called(1);
    });

    testWidgets('la vitesse courante est sélectionnée', (tester) async {
      when(() => h.player.speed).thenReturn(0.75);
      when(() => h.player.speedStream).thenAnswer((_) => Stream.value(0.75));
      await pumpSheet(tester, equalizer: otherEqualizer);
      await tester.pump();

      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '0,75×'))
            .selected,
        isTrue,
      );
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '1×'))
            .selected,
        isFalse,
      );
    });
  });

  group('boucle A-B', () {
    testWidgets('sans boucle : « Effacer » désactivé', (tester) async {
      await pumpSheet(tester, equalizer: otherEqualizer);

      expect(find.text('Aucune boucle'), findsOneWidget);
      expect(
        tester
            .widget<ButtonStyleButton>(_button('Effacer la boucle'))
            .onPressed,
        isNull,
      );
    });

    testWidgets('Point A, Point B, Effacer : texte « A 00:10 – B 00:20 »', (
      tester,
    ) async {
      await pumpSheet(tester, equalizer: otherEqualizer);

      await tester.tap(find.text('Point A'));
      await tester.pump();
      expect(find.text('A 00:10 – B non posé'), findsOneWidget);

      when(() => h.player.position).thenReturn(const Duration(seconds: 20));
      await tester.tap(find.text('Point B'));
      await tester.pump();
      expect(find.text('A 00:10 – B 00:20'), findsOneWidget);
      expect(h.service.abLoop.loop.value?.end, const Duration(seconds: 20));

      await tester.tap(find.text('Effacer la boucle'));
      await tester.pump();
      expect(find.text('Aucune boucle'), findsOneWidget);
      expect(h.service.abLoop.loop.value, isNull);
    });

    testWidgets('les boutons sont des cibles nommées de 48 dp', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpSheet(tester, equalizer: otherEqualizer);
      h.service.abLoop.setStart(const Duration(seconds: 1));
      await tester.pump();
      await tester.pump();

      for (final label in ['Point A', 'Point B', 'Effacer la boucle']) {
        final node = tester.getSemantics(find.text(label));
        expect(
          node,
          matchesSemantics(
            label: label,
            isButton: true,
            isEnabled: true,
            isFocusable: true,
            hasEnabledState: true,
            hasTapAction: true,
            hasFocusAction: true,
          ),
        );
        expect(tester.getSize(_button(label)).height, greaterThanOrEqualTo(48));
      }
      handle.dispose();
    });
  });

  group('égaliseur', () {
    final fixture = EqualizerFixture();

    setUp(fixture.setUp);
    tearDown(fixture.tearDown);

    testWidgets('la ligne ouvre la page Égaliseur', (tester) async {
      useSmallScreen(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showPlaybackOptionsSheet(
                  context,
                  equalizer: fixture.service,
                ),
                child: const Text('Options'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Options'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await tester.ensureVisible(find.text("Ouvrir l'égaliseur"));
      await tester.pump();
      await tester.tap(find.text("Ouvrir l'égaliseur"));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await fixture.settlePage(tester);
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(EqualizerPage), findsOneWidget);
      expect(find.byType(PlaybackOptionsSheet), findsNothing);
    });
  });

  group('thème', () {
    testWidgets(
      'la feuille garde le thème de l\'application, pas celui du lecteur',
      (tester) async {
        useSmallScreen(tester);
        await h.load(tester, buildSongs(2));
        await pumpApp(tester, const PlayerScreen(), theme: AppTheme.dark());
        await settleArtwork(tester);

        final scheme = AppTheme.darkScheme;
        final playerVariant = Theme.of(
          tester.element(find.byType(PlayerHeader)),
        ).colorScheme.onSurfaceVariant;
        expect(playerVariant, isNot(scheme.onSurfaceVariant));

        await tester.tap(find.byTooltip('Options de lecture'));
        await tester.pump(const Duration(milliseconds: 500));

        final sheetScheme = Theme.of(
          tester.element(find.byType(PlaybackOptionsSheet)),
        ).colorScheme;
        expect(find.byType(PlaybackOptionsSheet), findsOneWidget);
        expect(sheetScheme.onSurfaceVariant, scheme.onSurfaceVariant);
        expect(sheetScheme.onSurface, scheme.onSurface);
      },
    );
  });

  group('accessibilité', () {
    final themes = {'clair': AppTheme.light(), 'sombre': AppTheme.dark()};
    for (final MapEntry(key: name, value: theme) in themes.entries) {
      testWidgets('thème $name : cibles, libellés, contraste, 2,0', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        h.service.abLoop.setStart(const Duration(seconds: 1));
        h.service.sleepTimer.start(const Duration(minutes: 5));
        await pumpSheet(tester, equalizer: androidEqualizer, theme: theme);

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        expect(tester.takeException(), isNull);
        h.service.sleepTimer.cancel();
        handle.dispose();
      });
    }

    testWidgets('textScale 2,0 sur 360x640 : aucun débordement', (
      tester,
    ) async {
      useSmallScreen(tester);
      await pumpApp(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: PlaybackOptionsSheet(equalizer: androidEqualizer),
          ),
        ),
        textScale: 2,
      );

      expect(tester.takeException(), isNull);
    });
  });

  group('bouton Options et badge', () {
    Future<void> pumpButton(WidgetTester tester) => pumpApp(
      tester,
      Scaffold(body: PlaybackOptionsButton(onPressed: () {})),
    );

    bool badgeVisible(WidgetTester tester) =>
        tester.widget<Badge>(find.byType(Badge)).isLabelVisible;

    String valueOf(WidgetTester tester) => tester
        .getSemantics(find.byTooltip('Options de lecture'))
        .getSemanticsData()
        .value;

    testWidgets('aucun réglage : ni pastille ni valeur annoncée', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpButton(tester);
      await tester.pump();

      expect(badgeVisible(tester), isFalse);
      expect(valueOf(tester), isEmpty);
      handle.dispose();
    });

    testWidgets('minuterie active : pastille et « réglages actifs »', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpButton(tester);

      h.service.sleepTimer.start(const Duration(minutes: 5));
      await tester.pump();

      expect(badgeVisible(tester), isTrue);
      expect(valueOf(tester), 'réglages actifs');

      h.service.sleepTimer.cancel();
      await tester.pump();
      expect(badgeVisible(tester), isFalse);
      expect(valueOf(tester), isEmpty);
      handle.dispose();
    });

    testWidgets('boucle posée : pastille, retirée avec la boucle', (
      tester,
    ) async {
      await pumpButton(tester);

      h.service.abLoop.setStart(const Duration(seconds: 5));
      await tester.pump();
      expect(badgeVisible(tester), isTrue);

      h.service.abLoop.clear();
      await tester.pump();
      expect(badgeVisible(tester), isFalse);
    });

    testWidgets('vitesse différente de 1× : pastille', (tester) async {
      when(() => h.player.speed).thenReturn(1.5);
      when(() => h.player.speedStream).thenAnswer((_) => Stream.value(1.5));
      await pumpButton(tester);
      await tester.pump();

      expect(badgeVisible(tester), isTrue);
    });

    testWidgets('l\'appui appelle onPressed', (tester) async {
      var taps = 0;
      await pumpApp(
        tester,
        Scaffold(body: PlaybackOptionsButton(onPressed: () => taps++)),
      );

      await tester.tap(find.byTooltip('Options de lecture'));

      expect(taps, 1);
    });
  });
}
