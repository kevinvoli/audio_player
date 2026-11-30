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
                onToggleFavorite: (_) {},
                onTap: (_) {},
                onLongPress: (_) {},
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
}
