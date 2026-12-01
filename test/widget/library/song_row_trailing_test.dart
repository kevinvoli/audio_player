import 'package:audio_player/widget/library/song_row_trailing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/widget_harness.dart';

void main() {
  Future<void> pumpTrailing(
    WidgetTester tester, {
    bool isFavorite = false,
    VoidCallback? onToggleFavorite,
    VoidCallback? onPlayNext,
    VoidCallback? onAddToQueue,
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
        onPlayNext: onPlayNext,
        onAddToQueue: onAddToQueue,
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

  group('actions de file', () {
    Future<List<String>> menuLabels(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Options du morceau'));
      await tester.pumpAndSettle();
      return [
        for (final item in tester.widgetList<PopupMenuItem<Object?>>(
          find.byWidgetPredicate((w) => w is PopupMenuItem),
        ))
          (item.child! as Text).data!,
      ];
    }

    testWidgets('sans rappel de file : aucune entrée de file', (tester) async {
      await pumpTrailing(tester, onAddToPlaylist: () {});

      final labels = await menuLabels(tester);

      expect(labels, isNot(contains('Lire ensuite')));
      expect(labels, isNot(contains('Ajouter à la file')));
    });

    testWidgets('les deux entrées précèdent les autres actions', (
      tester,
    ) async {
      await pumpTrailing(
        tester,
        onPlayNext: () {},
        onAddToQueue: () {},
        onAddToPlaylist: () {},
        onRemove: () {},
      );

      expect(await menuLabels(tester), [
        'Lire ensuite',
        'Ajouter à la file',
        'Ajouter à une playlist',
        'Ajouter aux favoris',
        'Retirer',
      ]);
    });

    testWidgets('« Lire ensuite » seule suffit à afficher le menu', (
      tester,
    ) async {
      await pumpTrailing(tester, onPlayNext: () {});

      expect(await menuLabels(tester), ['Lire ensuite', 'Ajouter aux favoris']);
    });

    testWidgets('« Ajouter à la file » seule suffit à afficher le menu', (
      tester,
    ) async {
      await pumpTrailing(tester, onAddToQueue: () {});

      expect(await menuLabels(tester), [
        'Ajouter à la file',
        'Ajouter aux favoris',
      ]);
    });

    testWidgets('chaque entrée appelle son seul rappel', (tester) async {
      final calls = <String>[];
      await pumpTrailing(
        tester,
        onToggleFavorite: () => calls.add('favori'),
        onPlayNext: () => calls.add('ensuite'),
        onAddToQueue: () => calls.add('file'),
        onAddToPlaylist: () => calls.add('playlist'),
        onRemove: () => calls.add('retirer'),
        songTitle: 'A',
      );

      for (final label in ['Lire ensuite', 'Ajouter à la file']) {
        await tester.tap(find.byTooltip('Options de « A »'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      expect(calls, ['ensuite', 'file']);
    });
  });
}
