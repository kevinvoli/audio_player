import 'dart:async';

import 'package:audio_player/model/song.dart';
import 'package:audio_player/pages/player_screen.dart';
import 'package:audio_player/theme/app_theme.dart';
import 'package:audio_player/widget/common/empty_state.dart';
import 'package:audio_player/widget/mini_player_widget.dart';
import 'package:audio_player/widget/player/queue_button.dart';
import 'package:audio_player/widget/queue_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../factories/song_factory.dart';
import '../helpers/player_harness.dart';
import '../helpers/shuffle_simulator.dart';
import '../helpers/widget_harness.dart';

void main() {
  late WidgetHarness h;

  setUpAll(registerAudioFallbacks);

  setUp(() => h = WidgetHarness());

  tearDown(() => h.dispose());

  const order = <int>[2, 0, 3, 1];

  Future<void> pumpSheet(
    WidgetTester tester, {
    List<Song>? songs,
    int index = 0,
    bool shuffled = false,
    double textScale = 1,
  }) async {
    useSmallScreen(tester);
    if (shuffled) {
      when(
        () => h.player.shuffleModeEnabledStream,
      ).thenAnswer((_) => Stream.value(true));
      ShuffleSimulator(h, enabled: true).nextOrder = order;
    }
    if (songs != null) await h.load(tester, songs, index: index);
    await pumpApp(
      tester,
      const Scaffold(body: QueueSheet()),
      textScale: textScale,
    );
    await settleArtwork(tester);
    clearInteractions(h.player);
  }

  List<String> titles(WidgetTester tester) => [
    for (final tile in tester.widgetList<ListTile>(find.byType(ListTile)))
      (tile.title! as Text).data!,
  ];

  Finder row(String title) => find.widgetWithText(ListTile, title);

  Finder removeButton(String title) =>
      find.byTooltip('Retirer « $title » de la file');

  Finder handleOf(String title) =>
      find.descendant(of: row(title), matching: find.byIcon(Icons.drag_handle));

  // Un `drag` en un seul mouvement ne déclenche pas le glisser-déposer de
  // ReorderableListView : le geste doit avancer par petits pas.
  Future<void> dragHandle(WidgetTester tester, String title, int rows) async {
    final height = tester.getSize(row(title)).height;
    final gesture = await tester.startGesture(
      tester.getCenter(handleOf(title)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    const step = 12.0;
    for (var moved = 0.0; moved < rows.abs() * height + 1; moved += step) {
      await gesture.moveBy(Offset(0, step * rows.sign));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    await settleService(tester);
  }

  group('affichage', () {
    testWidgets("en-tête : titre, nombre de morceaux, pas d'ordre aléatoire", (
      tester,
    ) async {
      await pumpSheet(tester, songs: buildSongs(4));

      expect(find.text("File d'attente"), findsOneWidget);
      expect(find.text('4 morceaux'), findsOneWidget);
      expect(find.textContaining('Ordre aléatoire'), findsNothing);
    });

    testWidgets('un seul morceau : singulier', (tester) async {
      await pumpSheet(tester, songs: buildSongs(1));

      expect(find.text('1 morceau'), findsOneWidget);
    });

    testWidgets('mode aléatoire : « Ordre aléatoire » dans le résumé', (
      tester,
    ) async {
      await pumpSheet(tester, songs: buildSongs(4), shuffled: true);

      expect(find.text('4 morceaux · Ordre aléatoire'), findsOneWidget);
    });

    testWidgets("le titre de l'en-tête est un en-tête sémantique", (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpSheet(tester, songs: buildSongs(2));

      final data = tester
          .getSemantics(find.text("File d'attente"))
          .getSemanticsData();
      expect(data.flagsCollection.isHeader, isTrue);
      handle.dispose();
    });

    testWidgets("hors mode aléatoire : lignes dans l'ordre de la file", (
      tester,
    ) async {
      await pumpSheet(tester, songs: buildSongs(4));

      expect(titles(tester), ['Titre 0', 'Titre 1', 'Titre 2', 'Titre 3']);
    });

    testWidgets("mode aléatoire : lignes dans l'ordre de lecture", (
      tester,
    ) async {
      await pumpSheet(tester, songs: buildSongs(4), shuffled: true);

      expect(titles(tester), ['Titre 2', 'Titre 0', 'Titre 3', 'Titre 1']);
    });

    testWidgets('seul le morceau courant est mis en avant', (tester) async {
      await pumpSheet(tester, songs: buildSongs(4), index: 3, shuffled: true);

      final selected = [
        for (final tile in tester.widgetList<ListTile>(find.byType(ListTile)))
          if (tile.selected) (tile.title! as Text).data,
      ];
      expect(selected, ['Titre 3']);
      final title = tester.widget<Text>(find.text('Titre 3'));
      expect(title.style?.fontWeight, FontWeight.bold);
      expect(
        tester.widget<Text>(find.text('Titre 0')).style?.fontWeight,
        FontWeight.normal,
      );
    });

    testWidgets('le courant change avec la lecture', (tester) async {
      final sequence = fakeSequence(4);
      await pumpSheet(tester, songs: buildSongs(4));
      h.emitSequence(sequence, 0);
      await tester.pump();
      h.emitSequence(sequence, 2);
      await tester.pump();
      await tester.pump();

      final selected = [
        for (final tile in tester.widgetList<ListTile>(find.byType(ListTile)))
          if (tile.selected) (tile.title! as Text).data,
      ];
      expect(selected, ['Titre 2']);
    });

    testWidgets('file vide : état vide', (tester) async {
      await pumpSheet(tester);

      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.text("File d'attente vide"), findsOneWidget);
      expect(find.byType(ListTile), findsNothing);
    });

    testWidgets('restauration en cours : indicateur, ni en-tête ni lignes', (
      tester,
    ) async {
      await pumpSheet(tester, songs: buildSongs(3));

      unawaited(h.service.restoreSession());
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text("File d'attente"), findsNothing);
      expect(find.byType(ListTile), findsNothing);
    });

    testWidgets('la liste suit les ajouts à la file', (tester) async {
      await pumpSheet(tester, songs: buildSongs(3));

      await tester.runAsync(
        () => h.service.playNext(buildSong(path: '/m/n.mp3', title: 'Nouveau')),
      );
      await tester.pump();

      expect(titles(tester), ['Titre 0', 'Nouveau', 'Titre 1', 'Titre 2']);
      expect(find.text('4 morceaux'), findsOneWidget);
    });

    testWidgets('texte à 200 % : aucun débordement', (tester) async {
      await pumpSheet(tester, songs: buildSongs(4), textScale: 2);

      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'barre de navigation : la dernière ligne reste au-dessus du bas',
      (tester) async {
        const inset = 48.0;
        tester.view.viewPadding = const FakeViewPadding(bottom: inset);
        addTearDown(tester.view.reset);
        await pumpSheet(tester, songs: buildSongs(20));

        final list = find.byType(ReorderableListView);
        expect(
          tester.widget<ReorderableListView>(list).padding,
          const EdgeInsets.only(bottom: 16 + inset),
        );

        await tester.drag(list, const Offset(0, -5000));
        await tester.pumpAndSettle();

        expect(
          tester.getRect(row('Titre 19')).bottom,
          lessThanOrEqualTo(tester.getRect(list).bottom - 16 - inset),
        );
      },
    );
  });

  group('lecture', () {
    testWidgets("un appui lance l'index de file de la ligne (mode aléatoire)", (
      tester,
    ) async {
      await pumpSheet(tester, songs: buildSongs(4), index: 1, shuffled: true);

      await tester.tap(find.text('Titre 3'));
      await tester.pump();

      verify(() => h.player.seek(Duration.zero, index: 3)).called(1);
      verify(() => h.player.play()).called(1);
    });

    testWidgets('un appui hors mode aléatoire : index de la ligne', (
      tester,
    ) async {
      await pumpSheet(tester, songs: buildSongs(4));

      await tester.tap(find.text('Titre 2'));
      await tester.pump();

      verify(() => h.player.seek(Duration.zero, index: 2)).called(1);
    });
  });

  group('retrait', () {
    testWidgets('le bouton retire la ligne et la source de file', (
      tester,
    ) async {
      await pumpSheet(tester, songs: buildSongs(4));

      await tester.tap(removeButton('Titre 1'));
      await tester.pumpAndSettle();

      expect(titles(tester), ['Titre 0', 'Titre 2', 'Titre 3']);
      verify(() => h.player.removeAudioSourceAt(1)).called(1);
      expect(find.text('3 morceaux'), findsOneWidget);
    });

    testWidgets("mode aléatoire : l'index de file, pas la position", (
      tester,
    ) async {
      await pumpSheet(tester, songs: buildSongs(4), index: 1, shuffled: true);

      await tester.tap(removeButton('Titre 2'));
      await tester.pumpAndSettle();

      verify(() => h.player.removeAudioSourceAt(2)).called(1);
      expect(titles(tester), ['Titre 0', 'Titre 3', 'Titre 1']);
      expect(h.service.playOrder.value, [0, 2, 1]);
    });

    testWidgets('glisser une ligne la retire de la file', (tester) async {
      await pumpSheet(tester, songs: buildSongs(4));

      await tester.drag(row('Titre 2'), const Offset(-600, 0));
      await tester.pumpAndSettle();

      expect(titles(tester), ['Titre 0', 'Titre 1', 'Titre 3']);
      verify(() => h.player.removeAudioSourceAt(2)).called(1);
    });

    testWidgets('mode aléatoire : glisser retire le bon index de file', (
      tester,
    ) async {
      await pumpSheet(tester, songs: buildSongs(4), index: 1, shuffled: true);

      await tester.drag(row('Titre 3'), const Offset(-600, 0));
      await tester.pumpAndSettle();

      verify(() => h.player.removeAudioSourceAt(3)).called(1);
      expect(titles(tester), ['Titre 2', 'Titre 0', 'Titre 1']);
    });

    // `timedDrag` : un glissement lent, sans l'élan d'un fling qui retirerait
    // la ligne quel que soit le seuil.
    Future<void> slowSwipe(
      WidgetTester tester,
      String title,
      double share,
    ) async {
      final width = tester.getSize(row(title)).width;
      await tester.timedDrag(
        row(title),
        Offset(-width * share, 0),
        const Duration(seconds: 2),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('un glissement lent de 35 % de la largeur retire la ligne', (
      tester,
    ) async {
      await pumpSheet(tester, songs: buildSongs(4));

      await slowSwipe(tester, 'Titre 2', 0.35);

      expect(titles(tester), ['Titre 0', 'Titre 1', 'Titre 3']);
      verify(() => h.player.removeAudioSourceAt(2)).called(1);
    });

    testWidgets('un glissement lent de 15 % de la largeur ne retire rien', (
      tester,
    ) async {
      await pumpSheet(tester, songs: buildSongs(4));

      await slowSwipe(tester, 'Titre 2', 0.15);

      expect(titles(tester), ['Titre 0', 'Titre 1', 'Titre 2', 'Titre 3']);
      verifyNever(() => h.player.removeAudioSourceAt(any()));
    });

    testWidgets('un glissement vertical sur une ligne ne retire rien', (
      tester,
    ) async {
      await pumpSheet(tester, songs: buildSongs(4));

      await tester.timedDrag(
        row('Titre 2'),
        const Offset(0, -200),
        const Duration(seconds: 2),
      );
      await tester.pumpAndSettle();

      expect(titles(tester), ['Titre 0', 'Titre 1', 'Titre 2', 'Titre 3']);
      verifyNever(() => h.player.removeAudioSourceAt(any()));
    });

    testWidgets('retirer la dernière ligne : état vide', (tester) async {
      await pumpSheet(tester, songs: buildSongs(1));

      await tester.tap(removeButton('Titre 0'));
      await tester.pumpAndSettle();

      expect(find.byType(EmptyState), findsOneWidget);
      verify(() => h.player.stop()).called(1);
    });
  });

  group("pendant le chargement d'une autre file", () {
    testWidgets('glisser une ligne est refusé : elle revient en place', (
      tester,
    ) async {
      await pumpSheet(tester, songs: buildSongs(4));
      final gate = Completer<Duration?>();
      when(
        () => h.player.setAudioSources(
          any(),
          initialIndex: any(named: 'initialIndex'),
          initialPosition: any(named: 'initialPosition'),
          shuffleOrder: any(named: 'shuffleOrder'),
        ),
      ).thenAnswer((_) => gate.future);
      final loading = h.service.loadQueue(buildSongs(2));
      await tester.runAsync(pumpEventQueue);

      await tester.drag(row('Titre 2'), const Offset(-600, 0));
      await tester.pumpAndSettle();

      expect(titles(tester), ['Titre 0', 'Titre 1', 'Titre 2', 'Titre 3']);
      expect(h.service.queue.value, hasLength(4));
      verifyNever(() => h.player.removeAudioSourceAt(any()));
      expect(tester.takeException(), isNull);

      gate.complete(null);
      await tester.runAsync(() => loading);
      await tester.pumpAndSettle();

      expect(titles(tester), ['Titre 0', 'Titre 1']);
    });

    testWidgets('le bouton « Retirer » ne laisse aucun doublon après la fin', (
      tester,
    ) async {
      await pumpSheet(tester, songs: buildSongs(4));
      final gate = Completer<Duration?>();
      when(
        () => h.player.setAudioSources(
          any(),
          initialIndex: any(named: 'initialIndex'),
          initialPosition: any(named: 'initialPosition'),
          shuffleOrder: any(named: 'shuffleOrder'),
        ),
      ).thenAnswer((_) => gate.future);
      final next = buildSongs(3);
      final loading = h.service.loadQueue(next);
      await tester.runAsync(pumpEventQueue);

      await tester.tap(removeButton('Titre 1'));
      await tester.pumpAndSettle();
      verifyNever(() => h.player.removeAudioSourceAt(any()));

      gate.complete(null);
      await tester.runAsync(() => loading);
      await tester.pumpAndSettle();

      expect(h.service.queue.value, next);
      expect(titles(tester), ['Titre 0', 'Titre 1', 'Titre 2']);
    });
  });

  group('réordonnancement', () {
    testWidgets('descendre une ligne : positions finales transmises', (
      tester,
    ) async {
      final songs = buildSongs(4);
      await pumpSheet(tester, songs: songs);

      await dragHandle(tester, 'Titre 0', 2);

      verify(() => h.player.moveAudioSource(0, 2)).called(1);
      expect(titles(tester), ['Titre 1', 'Titre 2', 'Titre 0', 'Titre 3']);
      expect(h.service.queue.value, [songs[1], songs[2], songs[0], songs[3]]);
    });

    testWidgets('monter une ligne : positions finales transmises', (
      tester,
    ) async {
      await pumpSheet(tester, songs: buildSongs(4));

      await dragHandle(tester, 'Titre 3', -2);

      verify(() => h.player.moveAudioSource(3, 1)).called(1);
      expect(titles(tester), ['Titre 0', 'Titre 3', 'Titre 1', 'Titre 2']);
    });

    testWidgets('mode aléatoire : seul l\'ordre change, file inchangée', (
      tester,
    ) async {
      final songs = buildSongs(4);
      await pumpSheet(tester, songs: songs, index: 1, shuffled: true);

      await dragHandle(tester, 'Titre 2', 2);

      expect(titles(tester), ['Titre 0', 'Titre 3', 'Titre 2', 'Titre 1']);
      expect(h.service.playOrder.value, [0, 3, 2, 1]);
      expect(h.service.queue.value, songs);
      verify(() => h.player.moveAudioSource(1, 1)).called(1);
      verifyNever(() => h.player.shuffle());
    });

    testWidgets('le morceau courant reste mis en avant après le déplacement', (
      tester,
    ) async {
      await pumpSheet(tester, songs: buildSongs(4), index: 0);

      await dragHandle(tester, 'Titre 0', 2);

      final selected = [
        for (final tile in tester.widgetList<ListTile>(find.byType(ListTile)))
          if (tile.selected) (tile.title! as Text).data,
      ];
      expect(selected, ['Titre 0']);
      expect(h.service.currentIndex, 2);
    });

    testWidgets('une poignée lâchée sur place ne déplace rien', (tester) async {
      await pumpSheet(tester, songs: buildSongs(4));

      await tester.drag(handleOf('Titre 1'), const Offset(0, 4));
      await tester.pumpAndSettle();

      verifyNever(() => h.player.moveAudioSource(any(), any()));
      expect(titles(tester), ['Titre 0', 'Titre 1', 'Titre 2', 'Titre 3']);
    });
  });

  group('deux morceaux de même chemin', () {
    List<Song> duplicates() => [
      buildSong(path: '/musique/dup.mp3', title: 'Dup A'),
      buildSong(path: '/musique/autre.mp3', title: 'Autre'),
      buildSong(path: '/musique/dup.mp3', title: 'Dup B'),
    ];

    testWidgets('affichage sans exception', (tester) async {
      await pumpSheet(tester, songs: duplicates(), index: 1);

      expect(titles(tester), ['Dup A', 'Autre', 'Dup B']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('retirer le second exemplaire : le bon index de file', (
      tester,
    ) async {
      await pumpSheet(tester, songs: duplicates(), index: 1);

      await tester.tap(removeButton('Dup B'));
      await tester.pumpAndSettle();

      verify(() => h.player.removeAudioSourceAt(2)).called(1);
      expect(titles(tester), ['Dup A', 'Autre']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('glisser le second exemplaire le retire seul', (tester) async {
      await pumpSheet(tester, songs: duplicates(), index: 1);

      await tester.drag(row('Dup B'), const Offset(-600, 0));
      await tester.pumpAndSettle();

      expect(titles(tester), ['Dup A', 'Autre']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('réordonner le second exemplaire', (tester) async {
      await pumpSheet(tester, songs: duplicates(), index: 1);

      await dragHandle(tester, 'Dup B', -2);

      expect(titles(tester), ['Dup B', 'Dup A', 'Autre']);
      expect(tester.takeException(), isNull);
    });
  });

  group('accessibilité', () {
    testWidgets('boutons de retrait et poignées : cibles de 48 dp', (
      tester,
    ) async {
      await pumpSheet(tester, songs: buildSongs(3));

      for (var i = 0; i < 3; i++) {
        final size = tester.getSize(removeButton('Titre $i'));
        expect(size.width, greaterThanOrEqualTo(48), reason: 'retrait $i');
        expect(size.height, greaterThanOrEqualTo(48), reason: 'retrait $i');
        final handle = tester.getSize(
          find.descendant(
            of: row('Titre $i'),
            matching: find.byWidgetPredicate(
              (w) => w is SizedBox && w.child is Icon,
            ),
          ),
        );
        expect(handle.width, greaterThanOrEqualTo(48), reason: 'poignée $i');
        expect(handle.height, greaterThanOrEqualTo(48), reason: 'poignée $i');
      }
    });

    testWidgets('libellés : poignée annoncée avec la ligne, retrait nommé', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpSheet(tester, songs: buildSongs(2));

      for (var i = 0; i < 2; i++) {
        expect(
          find.bySemanticsLabel(RegExp('Déplacer « Titre $i »')),
          findsOneWidget,
        );
        expect(
          tester
              .getSemantics(removeButton('Titre $i'))
              .getSemanticsData()
              .tooltip,
          'Retirer « Titre $i » de la file',
        );
      }
      handle.dispose();
    });

    for (final shuffled in [false, true]) {
      testWidgets(
        'cibles, libellés et contraste${shuffled ? ' (aléatoire)' : ''}',
        (tester) async {
          final handle = tester.ensureSemantics();
          await pumpSheet(
            tester,
            songs: buildSongs(4),
            index: 1,
            shuffled: shuffled,
          );

          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          handle.dispose();
        },
      );
    }
  });

  group('ouverture', () {
    Future<void> pumpMini(WidgetTester tester, {VoidCallback? onTap}) async {
      useSmallScreen(tester);
      await h.load(tester, buildSongs(3), index: 1);
      await pumpApp(
        tester,
        Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: MiniPlayerWidget(onTap: onTap ?? () {}),
          ),
        ),
      );
      await settleArtwork(tester);
    }

    Future<void> openFrom(WidgetTester tester, Finder button) async {
      await tester.ensureVisible(button);
      await tester.pump();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    final miniButton = find.byTooltip("File d'attente");
    final playerButton = find.byType(QueueButton);

    testWidgets('mini-player : le bouton ouvre la feuille', (tester) async {
      await pumpMini(tester);
      expect(find.byType(QueueSheet), findsNothing);

      await openFrom(tester, miniButton);

      expect(find.byType(QueueSheet), findsOneWidget);
      expect(find.text("File d'attente"), findsOneWidget);
      expect(find.text('3 morceaux'), findsOneWidget);
    });

    testWidgets("mini-player : l'ouverture n'ouvre pas le lecteur", (
      tester,
    ) async {
      var taps = 0;
      await pumpMini(tester, onTap: () => taps++);

      await openFrom(tester, miniButton);

      expect(taps, 0);
    });

    testWidgets('mini-player : le bouton est une cible de 48 dp', (
      tester,
    ) async {
      await pumpMini(tester);

      final size = tester.getSize(find.byTooltip("File d'attente"));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('lecteur plein écran : le bouton ouvre la feuille', (
      tester,
    ) async {
      useSmallScreen(tester);
      await h.load(tester, buildSongs(3));
      await pumpApp(tester, const PlayerScreen());
      await settleArtwork(tester);

      await openFrom(tester, playerButton);

      expect(find.byType(QueueSheet), findsOneWidget);
      expect(find.text('3 morceaux'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('lecteur : la feuille garde le thème de l’application', (
      tester,
    ) async {
      useSmallScreen(tester);
      await h.load(tester, buildSongs(3));
      await pumpApp(tester, const PlayerScreen());
      await settleArtwork(tester);

      await openFrom(tester, playerButton);

      final theme = Theme.of(tester.element(find.byType(QueueSheet)));
      expect(theme.colorScheme, AppTheme.light().colorScheme);
    });

    testWidgets('lecteur : le bouton est une cible de 48 dp', (tester) async {
      useSmallScreen(tester);
      await h.load(tester, buildSongs(3));
      await pumpApp(tester, const PlayerScreen());
      await settleArtwork(tester);

      final size = tester.getSize(playerButton);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets(
      'lecteur : le bouton porte le libellé et le style des paroles',
      (tester) async {
        useSmallScreen(tester);
        await h.load(tester, buildSongs(3));
        await pumpApp(tester, const PlayerScreen());
        await settleArtwork(tester);

        expect(
          find.descendant(
            of: playerButton,
            matching: find.text("File d'attente"),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: playerButton,
            matching: find.byIcon(Icons.queue_music),
          ),
          findsOneWidget,
        );
      },
    );
  });
}
