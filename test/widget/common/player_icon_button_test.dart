import 'package:audio_player/widget/common/player_icon_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpButton(WidgetTester tester, PlayerIconButton button) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Center(child: button)),
        ),
      );

  testWidgets('compact : cible minimale de 48x48 même avec une petite icône', (
    tester,
  ) async {
    await pumpButton(
      tester,
      PlayerIconButton(
        icon: Icons.skip_next,
        tooltip: 'Morceau suivant',
        size: 20,
        compact: true,
        onPressed: () {},
      ),
    );

    expect(tester.getSize(find.byType(IconButton)), const Size(48, 48));
  });

  testWidgets('non compact : jamais sous 48x48', (tester) async {
    await pumpButton(
      tester,
      PlayerIconButton(
        icon: Icons.shuffle,
        tooltip: 'Lecture aléatoire',
        size: 20,
        onPressed: () {},
      ),
    );

    expect(tester.getSize(find.byType(IconButton)), const Size(48, 48));
  });

  testWidgets('le tooltip nomme le bouton', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpButton(
      tester,
      PlayerIconButton(
        icon: Icons.skip_next,
        tooltip: 'Morceau suivant',
        onPressed: () {},
      ),
    );

    expect(
      tester.getSemantics(find.byType(PlayerIconButton)),
      matchesSemantics(
        isButton: true,
        isEnabled: true,
        isFocusable: true,
        hasEnabledState: true,
        hasTapAction: true,
        hasFocusAction: true,
        tooltip: 'Morceau suivant',
      ),
    );
    handle.dispose();
  });

  for (final toggled in [true, false]) {
    testWidgets('toggled: $toggled arrive sur le nœud du bouton', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpButton(
        tester,
        PlayerIconButton(
          icon: Icons.favorite,
          tooltip: 'Favori',
          toggled: toggled,
          onPressed: () {},
        ),
      );

      expect(
        tester.getSemantics(find.byType(PlayerIconButton)),
        matchesSemantics(
          isButton: true,
          isEnabled: true,
          isFocusable: true,
          hasEnabledState: true,
          hasToggledState: true,
          isToggled: toggled,
          hasTapAction: true,
          hasFocusAction: true,
          tooltip: 'Favori',
        ),
      );
      handle.dispose();
    });
  }

  testWidgets('sans état : aucun état de bascule annoncé', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpButton(
      tester,
      PlayerIconButton(icon: Icons.stop, tooltip: 'Arrêter', onPressed: () {}),
    );

    final data = tester
        .getSemantics(find.byType(PlayerIconButton))
        .getSemanticsData();
    expect(data.flagsCollection.hasToggledState, isFalse);
    handle.dispose();
  });

  testWidgets('semanticValue : valeur portée par le nœud du bouton', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpButton(
      tester,
      PlayerIconButton(
        icon: Icons.repeat,
        tooltip: 'Répétition',
        semanticValue: 'tout',
        onPressed: () {},
      ),
    );

    expect(
      tester.getSemantics(find.byType(PlayerIconButton)),
      matchesSemantics(
        isButton: true,
        isEnabled: true,
        isFocusable: true,
        hasEnabledState: true,
        hasTapAction: true,
        hasFocusAction: true,
        tooltip: 'Répétition',
        value: 'tout',
      ),
    );
    handle.dispose();
  });
}
