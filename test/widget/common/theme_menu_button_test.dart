import 'package:audio_player/services/theme_controller.dart';
import 'package:audio_player/widget/common/menu_icon_button.dart';
import 'package:audio_player/widget/common/theme_menu_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/widget_harness.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    themeModeNotifier.value = ThemeMode.dark;
  });

  Future<void> pumpButton(WidgetTester tester) => pumpApp(
    tester,
    const Scaffold(
      body: Align(alignment: Alignment.topRight, child: ThemeMenuButton()),
    ),
  );

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Thème'));
    await tester.pumpAndSettle();
  }

  testWidgets('bouton nommé « Thème », cible de 48 dp', (tester) async {
    await pumpButton(tester);

    expect(find.byTooltip('Thème'), findsOneWidget);
    expect(tester.getSize(find.byTooltip('Thème')), const Size(48, 48));
  });

  testWidgets('propose Clair, Sombre et Système', (tester) async {
    await pumpButton(tester);
    await openMenu(tester);

    expect(find.text('Clair'), findsOneWidget);
    expect(find.text('Sombre'), findsOneWidget);
    expect(find.text('Système'), findsOneWidget);
  });

  for (final (mode, label) in [
    (ThemeMode.light, 'Clair'),
    (ThemeMode.dark, 'Sombre'),
    (ThemeMode.system, 'Système'),
  ]) {
    testWidgets('choisir « $label » applique et persiste le mode', (
      tester,
    ) async {
      themeModeNotifier.value = mode == ThemeMode.light
          ? ThemeMode.dark
          : ThemeMode.light;
      await pumpButton(tester);
      await openMenu(tester);

      await tester.tap(find.text(label));
      await tester.pumpAndSettle();

      expect(themeModeNotifier.value, mode);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('theme_mode'), mode.name);
    });
  }

  for (final (mode, label) in [
    (ThemeMode.light, 'Clair'),
    (ThemeMode.dark, 'Sombre'),
    (ThemeMode.system, 'Système'),
  ]) {
    testWidgets('mode courant « $label » : seule cette option est cochée', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      themeModeNotifier.value = mode;
      await pumpButton(tester);
      await openMenu(tester);

      for (final (_, other) in [
        (ThemeMode.light, 'Clair'),
        (ThemeMode.dark, 'Sombre'),
        (ThemeMode.system, 'Système'),
      ]) {
        final data = tester.getSemantics(find.text(other)).getSemanticsData();
        expect(
          data.flagsCollection.isChecked,
          other == label ? isTrue : isFalse,
        );
      }
      expect(
        find.descendant(
          of: find.widgetWithText(CheckedMenuItem<ThemeMode>, label),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });
  }

  testWidgets('guidelines : cibles tactiles, libellés et contraste', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpButton(tester);
    await openMenu(tester);

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });
}
