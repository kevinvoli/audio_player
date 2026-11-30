import 'package:audio_player/pages/equalizer_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/equalizer_fixture.dart';
import '../helpers/widget_harness.dart';

void main() {
  final equalizer = EqualizerFixture();

  setUp(equalizer.setUp);

  tearDown(equalizer.tearDown);

  Future<void> pumpPage(WidgetTester tester) async {
    useSmallScreen(tester);
    await pumpApp(tester, EqualizerPage(service: equalizer.service));
    await equalizer.settlePage(tester);
  }

  Slider bandSlider(WidgetTester tester, int index) =>
      tester.widget<Slider>(find.byType(Slider).at(index));

  testWidgets("l'interrupteur est une ligne du corps, pas de l'AppBar", (
    tester,
  ) async {
    await pumpPage(tester);

    expect(find.widgetWithText(SwitchListTile, 'Égaliseur activé'), findsOne);
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.byType(Switch)),
      findsNothing,
    );
    expect(find.text('Actif'), findsNothing);
  });

  testWidgets('chaque bande annonce son nom et sa valeur', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpPage(tester);

    final data = tester
        .getSemantics(find.byType(Slider).first)
        .getSemanticsData();
    expect(data.label, 'Bande 60 Hz');
    expect(data.value, '-6 dB');
    expect(data.hasAction(SemanticsAction.increase), isTrue);
    expect(data.hasAction(SemanticsAction.decrease), isTrue);

    final last = tester
        .getSemantics(find.byType(Slider).last)
        .getSemanticsData();
    expect(last.label, 'Bande 1.5 kHz');
    expect(last.value, '+6 dB');
    handle.dispose();
  });

  testWidgets('la valeur de chaque bande est affichée en dB', (tester) async {
    await pumpPage(tester);

    expect(find.text('-6 dB'), findsOneWidget);
    expect(find.text('+3 dB'), findsOneWidget);
    expect(find.text('+0 dB'), findsOneWidget);
  });

  testWidgets('désactivé : curseurs inertes sans AbsorbPointer ni Opacity', (
    tester,
  ) async {
    equalizer.enabled = false;
    await pumpPage(tester);

    expect(bandSlider(tester, 0).onChanged, isNull);
    expect(
      find.ancestor(
        of: find.byType(Slider).first,
        matching: find.byType(Opacity),
      ),
      findsNothing,
    );
    expect(
      find.ancestor(
        of: find.byType(Slider).first,
        matching: find.byWidgetPredicate(
          (w) => w is AbsorbPointer && w.absorbing,
        ),
      ),
      findsNothing,
    );
  });

  testWidgets("activer l'interrupteur active les curseurs", (tester) async {
    equalizer.enabled = false;
    await pumpPage(tester);
    expect(bandSlider(tester, 0).onChanged, isNull);

    await tester.tap(find.byType(SwitchListTile));
    await tester.pump();

    expect(bandSlider(tester, 0).onChanged, isNotNull);
    expect(equalizer.enabled, isTrue);
  });
}
