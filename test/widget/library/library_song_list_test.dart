import 'dart:async';

import 'package:audio_player/model/song.dart';
import 'package:audio_player/widget/library/library_song_list.dart';
import 'package:audio_player/widget/pulsing_bars_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../factories/song_factory.dart';
import '../../helpers/player_harness.dart';

void main() {
  late PlayerHarness h;
  late StreamController<bool> playing;
  late int playingListens;
  late List<Song> songs;

  setUpAll(registerAudioFallbacks);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    h = PlayerHarness();
    playingListens = 0;
    playing = StreamController<bool>.broadcast(
      onListen: () => playingListens++,
    );
    when(() => h.player.playingStream).thenAnswer((_) => playing.stream);
    songs = buildSongs(30);
  });

  tearDown(() async {
    await playing.close();
    await h.dispose();
  });

  Future<void> pumpList(
    WidgetTester tester, {
    List<Song>? shown,
    ValueChanged<Song>? onRemove,
    ValueChanged<Song>? onAddToPlaylist,
    ValueChanged<Song>? onPlayNext,
    ValueChanged<Song>? onAddToQueue,
    ValueChanged<String>? onToggleFavorite,
    double textScale = 1,
    int currentIndex = 1,
  }) async {
    await tester.runAsync(
      () => h.service.loadQueue(songs, initialIndex: currentIndex),
    );
    final visible = List<Song>.of(shown ?? songs);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => LibrarySongList(
                service: h.service,
                shown: visible,
                favorites: const {},
                onToggleFavorite: (path) => onToggleFavorite?.call(path),
                onTap: (_) {},
                onAddToPlaylist: (song) => onAddToPlaylist?.call(song),
                onPlayNext: onPlayNext,
                onAddToQueue: onAddToQueue,
                onRemove: (song) {
                  onRemove?.call(song);
                  setState(() => visible.remove(song));
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  ListTile tileAt(WidgetTester tester, int index) =>
      tester.widget<ListTile>(find.byType(ListTile).at(index));

  testWidgets('une seule écoute de playingStream pour toute la liste', (
    tester,
  ) async {
    await pumpList(tester);

    expect(playingListens, 1);
    playing.add(true);
    await tester.pump();
    expect(playingListens, 1);
  });

  testWidgets('seule la ligne courante est sélectionnée', (tester) async {
    await pumpList(tester);

    expect(tileAt(tester, 0).selected, isFalse);
    expect(tileAt(tester, 1).selected, isTrue);
    expect(tileAt(tester, 2).selected, isFalse);
  });

  testWidgets("l'état de lecture n'anime que la ligne courante", (
    tester,
  ) async {
    await pumpList(tester);
    expect(find.byType(PulsingBarsWidget), findsNothing);

    playing.add(true);
    await tester.pump();

    expect(find.byType(PulsingBarsWidget), findsOneWidget);
    playing.add(false);
    await tester.pump();
    expect(find.byType(PulsingBarsWidget), findsNothing);
  });

  for (final scale in [1.0, 1.5, 2.0]) {
    testWidgets('lignes de hauteur fixe sans débordement (texte x$scale)', (
      tester,
    ) async {
      await pumpList(tester, textScale: scale);

      final first = tester.getRect(find.byType(ListTile).at(0));
      final second = tester.getRect(find.byType(ListTile).at(1));
      final expected = 64 * (scale < 1 ? 1 : scale);
      expect(first.height, expected);
      expect(second.top - first.top, expected + 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('glisser une ligne appelle onRemove et la retire', (
    tester,
  ) async {
    final removed = <Song>[];
    await pumpList(tester, onRemove: removed.add);

    await tester.drag(find.byType(ListTile).first, const Offset(-600, 0));
    await tester.pumpAndSettle();

    expect(removed, [songs.first]);
    expect(find.text('Titre 0'), findsNothing);
    expect(find.text('Titre 1'), findsOneWidget);
  });

  group('menu « ⋮ » de ligne', () {
    Future<void> choose(WidgetTester tester, int row, String label) async {
      await tester.tap(find.byTooltip('Options de « Titre $row »'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    testWidgets('« Ajouter à une playlist » reçoit le morceau de la ligne', (
      tester,
    ) async {
      final added = <Song>[];
      await pumpList(tester, onAddToPlaylist: added.add);

      await choose(tester, 2, 'Ajouter à une playlist');

      expect(added, [songs[2]]);
    });

    testWidgets('« Lire ensuite » reçoit le morceau de la ligne', (
      tester,
    ) async {
      final next = <Song>[];
      final queued = <Song>[];
      await pumpList(tester, onPlayNext: next.add, onAddToQueue: queued.add);

      await choose(tester, 5, 'Lire ensuite');

      expect(next, [songs[5]]);
      expect(queued, isEmpty);
    });

    testWidgets('« Ajouter à la file » reçoit le morceau de la ligne', (
      tester,
    ) async {
      final next = <Song>[];
      final queued = <Song>[];
      await pumpList(tester, onPlayNext: next.add, onAddToQueue: queued.add);

      await choose(tester, 6, 'Ajouter à la file');

      expect(queued, [songs[6]]);
      expect(next, isEmpty);
    });

    testWidgets('sans rappels de file : entrées absentes du menu', (
      tester,
    ) async {
      await pumpList(tester);

      await tester.tap(find.byTooltip('Options de « Titre 0 »'));
      await tester.pumpAndSettle();

      expect(find.text('Lire ensuite'), findsNothing);
      expect(find.text('Ajouter à la file'), findsNothing);
    });

    testWidgets('l’appui long reste disponible', (tester) async {
      final added = <Song>[];
      await pumpList(tester, onAddToPlaylist: added.add);

      await tester.longPress(find.text('Titre 3'));
      await tester.pumpAndSettle();

      expect(added, [songs[3]]);
    });

    testWidgets('« Ajouter aux favoris » reçoit le chemin du morceau', (
      tester,
    ) async {
      final toggled = <String>[];
      await pumpList(tester, onToggleFavorite: toggled.add);

      await choose(tester, 4, 'Ajouter aux favoris');

      expect(toggled, [songs[4].path]);
    });

    testWidgets('« Retirer » appelle onRemove et retire la ligne', (
      tester,
    ) async {
      final removed = <Song>[];
      await pumpList(tester, onRemove: removed.add);

      await choose(tester, 0, 'Retirer');

      expect(removed, [songs.first]);
      expect(find.text('Titre 0'), findsNothing);
      expect(find.text('Titre 1'), findsOneWidget);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('cible de 48 dp et pas de débordement (texte x$scale)', (
        tester,
      ) async {
        await pumpList(tester, textScale: scale);

        expect(
          tester.getSize(find.byTooltip('Options de « Titre 0 »')),
          const Size(48, 48),
        );
        expect(tester.takeException(), isNull);
      });
    }
  });
}
