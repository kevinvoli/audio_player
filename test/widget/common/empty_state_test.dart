import 'package:audio_player/widget/common/empty_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/widget_harness.dart';

void main() {
  Future<void> pumpEmpty(WidgetTester tester, EmptyState state) =>
      pumpApp(tester, Scaffold(body: state));

  testWidgets('titre et icône seuls', (tester) async {
    await pumpEmpty(
      tester,
      const EmptyState(icon: Icons.playlist_add, title: 'Aucune playlist'),
    );

    expect(find.text('Aucune playlist'), findsOneWidget);
    expect(find.byIcon(Icons.playlist_add), findsOneWidget);
    expect(find.byType(Text), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('l\'icône est décorative : exclue de la sémantique', (
    tester,
  ) async {
    await pumpEmpty(
      tester,
      const EmptyState(icon: Icons.playlist_add, title: 'Aucune playlist'),
    );

    expect(
      find.ancestor(
        of: find.byIcon(Icons.playlist_add),
        matching: find.byType(ExcludeSemantics),
      ),
      findsOneWidget,
    );
  });

  testWidgets('affiche le sous-titre quand il est fourni', (tester) async {
    await pumpEmpty(
      tester,
      const EmptyState(
        icon: Icons.music_off,
        title: 'Vide',
        subtitle: 'Ajoutez des morceaux',
      ),
    );

    expect(find.text('Vide'), findsOneWidget);
    expect(find.text('Ajoutez des morceaux'), findsOneWidget);
  });

  testWidgets('affiche l\'action et la rend utilisable', (tester) async {
    var taps = 0;
    await pumpEmpty(
      tester,
      EmptyState(
        icon: Icons.folder_open,
        title: 'Vide',
        action: FilledButton(onPressed: () => taps++, child: const Text('Go')),
      ),
    );

    await tester.tap(find.text('Go'));

    expect(taps, 1);
  });

  testWidgets('petit écran et grand texte : défile sans débordement', (
    tester,
  ) async {
    useSmallScreen(tester, landscape: true);
    await pumpApp(
      tester,
      Scaffold(
        body: EmptyState(
          icon: Icons.folder_open,
          title: 'Vide',
          subtitle: 'Sous-titre',
          action: FilledButton(onPressed: () {}, child: const Text('Go')),
        ),
      ),
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
  });
}
