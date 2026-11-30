import 'package:audio_player/theme/app_theme.dart';
import 'package:audio_player/theme/artwork_contrast.dart';
import 'package:audio_player/widget/player/dominant_color_background.dart';
import 'package:audio_player/widget/player/dominant_color_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<LinearGradient> pumpGradient(
    WidgetTester tester,
    DominantColorController controller,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: DominantColorBackground(
          controller: controller,
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final box = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(DominantColorBackground),
        matching: find.byType(DecoratedBox),
      ),
    );
    return (box.decoration as BoxDecoration).gradient! as LinearGradient;
  }

  testWidgets('valeur null : haut du dégradé issu de primaryContainer', (
    tester,
  ) async {
    final controller = DominantColorController();
    addTearDown(controller.dispose);
    final scheme = AppTheme.lightScheme;

    final gradient = await pumpGradient(tester, controller);

    expect(gradient.colors.first, artworkGradientTop(scheme, null));
    expect(gradient.colors.last, scheme.surface);
  });

  testWidgets('couleur dominante : mélangée à surface', (tester) async {
    const yellow = Color(0xFFFFEB3B);
    final controller = DominantColorController()..value = yellow;
    addTearDown(controller.dispose);

    final gradient = await pumpGradient(tester, controller);

    expect(
      gradient.colors.first,
      artworkGradientTop(AppTheme.lightScheme, yellow),
    );
  });
}
