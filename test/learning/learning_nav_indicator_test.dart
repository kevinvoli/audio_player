import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:audio_player/learning/learning_settings.dart';
import 'package:audio_player/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/player_harness.dart';
import '../helpers/widget_harness.dart';
import 'learning_nav_harness.dart';

void main() {
  late WidgetHarness h;

  setUpAll(registerAudioFallbacks);

  setUp(() => h = createLearningNavHarness());

  tearDown(() => disposeLearningNav(h));

  /// Pixel peint à gauche de l'icône de l'onglet [tab] : la pastille y est
  /// peinte par `Ink` sur le `Material` de la barre, ce que les valeurs
  /// d'animation du widget ne reflètent pas.
  Future<Color> pixelBesideIcon(WidgetTester tester, int tab) async {
    final indicator = find.descendant(
      of: find.byType(NavigationDestination).at(tab),
      matching: find.byType(NavigationIndicator),
    );
    final probe = tester.getCenter(indicator) - const Offset(28, 0);
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byType(RepaintBoundary).first,
    );
    final pixel = await tester.runAsync(() async {
      final ui.Image image = await boundary.toImage();
      final ByteData data = (await image.toByteData())!;
      final int offset =
          (probe.dy.round() * image.width + probe.dx.round()) * 4;
      return Color.fromARGB(
        data.getUint8(offset + 3),
        data.getUint8(offset),
        data.getUint8(offset + 1),
        data.getUint8(offset + 2),
      );
    });
    return pixel!;
  }

  void expectIndicatorPainted(Color actual) {
    final expected = AppTheme.lightScheme.secondaryContainer;
    expect(actual.toARGB32(), expected.toARGB32());
  }

  testWidgets('désactiver le mode depuis Apprendre : la pastille de la '
      'Bibliothèque est peinte', (tester) async {
    learningEnabled.value = true;
    await pumpLearningNav(tester, h);
    await tester.pumpAndSettle();
    expectIndicatorPainted(await pixelBesideIcon(tester, 0));

    await goToLearn(tester);
    await tester.pumpAndSettle();

    await setEnabled(tester, false);
    await tester.pumpAndSettle();

    expect(tabCount(tester), 2);
    expect(selectedTab(tester), 0);
    expectIndicatorPainted(await pixelBesideIcon(tester, 0));
  });
}
