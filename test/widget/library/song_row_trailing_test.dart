import 'package:audio_player/widget/library/song_row_trailing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/widget_harness.dart';

void main() {
  Future<void> pumpTrailing(
    WidgetTester tester, {
    bool isFavorite = false,
    VoidCallback? onToggleFavorite,
    VoidCallback? onAddToPlaylist,
    VoidCallback? onRemove,
    String? songTitle,
  }) => pumpApp(
    tester,
    Scaffold(
      body: SongRowTrailing(
        isFavorite: isFavorite,
        onToggleFavorite: onToggleFavorite ?? () {},
        isCurrent: false,
        isPlaying: false,
        onAddToPlaylist: onAddToPlaylist,
        onRemove: onRemove,
        songTitle: songTitle,
      ),
    ),
  );

  testWidgets('constructeur historique : pas de menu', (tester) async {
    await pumpTrailing(tester);

    expect(find.byIcon(Icons.more_vert), findsNothing);
    expect(find.byTooltip('Favori'), findsOneWidget);
  });

  testWidgets('menu nommé d’après le titre, cible de 48 dp', (tester) async {
    await pumpTrailing(
      tester,
      onAddToPlaylist: () {},
      onRemove: () {},
      songTitle: 'Bohemian',
    );

    final menu = find.byTooltip('Options de « Bohemian »');
    expect(menu, findsOneWidget);
    expect(tester.getSize(menu), const Size(48, 48));
  });

  testWidgets('sans titre : libellé générique', (tester) async {
    await pumpTrailing(tester, onAddToPlaylist: () {});

    expect(find.byTooltip('Options du morceau'), findsOneWidget);
  });

  testWidgets('les trois actions appellent leur rappel', (tester) async {
    final calls = <String>[];
    await pumpTrailing(
      tester,
      onToggleFavorite: () => calls.add('favori'),
      onAddToPlaylist: () => calls.add('playlist'),
      onRemove: () => calls.add('retirer'),
      songTitle: 'A',
    );

    for (final label in [
      'Ajouter à une playlist',
      'Ajouter aux favoris',
      'Retirer',
    ]) {
      await tester.tap(find.byTooltip('Options de « A »'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    expect(calls, ['playlist', 'favori', 'retirer']);
  });

  testWidgets('favori existant : « Retirer des favoris »', (tester) async {
    await pumpTrailing(tester, isFavorite: true, onRemove: () {});

    await tester.tap(find.byTooltip('Options du morceau'));
    await tester.pumpAndSettle();

    expect(find.text('Retirer des favoris'), findsOneWidget);
    expect(find.text('Ajouter aux favoris'), findsNothing);
  });

  testWidgets('sans onRemove : pas d’entrée « Retirer »', (tester) async {
    await pumpTrailing(tester, onAddToPlaylist: () {});

    await tester.tap(find.byTooltip('Options du morceau'));
    await tester.pumpAndSettle();

    expect(find.text('Retirer'), findsNothing);
    expect(find.text('Ajouter à une playlist'), findsOneWidget);
  });
}
