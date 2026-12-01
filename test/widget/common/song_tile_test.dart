import 'package:audio_player/services/artwork_cache.dart';
import 'package:audio_player/widget/common/song_tile.dart';
import 'package:audio_player/widget/pulsing_bars_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../factories/song_factory.dart';
import '../../helpers/widget_harness.dart';

void main() {
  setUp(() {
    ArtworkBytesCache.debugOverride = ArtworkBytesCache(
      reader: (_) async => null,
    );
  });

  tearDown(() => ArtworkBytesCache.debugOverride = null);

  Future<void> pumpTile(WidgetTester tester, SongTile tile) async {
    await pumpApp(tester, Scaffold(body: tile));
    await settleArtwork(tester);
  }

  TextStyle? titleStyle(WidgetTester tester, String title) =>
      tester.widget<Text>(find.text(title)).style;

  Color primary(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(SongTile))).colorScheme.primary;

  testWidgets('affiche le titre et l\'artiste', (tester) async {
    await pumpTile(
      tester,
      SongTile(
        song: buildSong(title: 'Aurore', artist: 'Lumen'),
      ),
    );

    expect(find.text('Aurore'), findsOneWidget);
    expect(find.text('Lumen'), findsOneWidget);
  });

  testWidgets('sans métadonnées : nom de fichier et artiste par défaut', (
    tester,
  ) async {
    final song = buildSong(path: '/musique/sans_titre.mp3');
    await pumpTile(tester, SongTile(song: song));

    expect(find.text('sans_titre'), findsOneWidget);
    expect(find.text(song.displayArtist), findsOneWidget);
  });

  testWidgets('morceau ordinaire : ni sélection, ni indicateur, ni gras', (
    tester,
  ) async {
    await pumpTile(tester, SongTile(song: buildSong(title: 'Aurore')));

    expect(tester.widget<ListTile>(find.byType(ListTile)).selected, isFalse);
    expect(find.byType(PulsingBarsWidget), findsNothing);
    expect(titleStyle(tester, 'Aurore')?.fontWeight, FontWeight.normal);
    expect(titleStyle(tester, 'Aurore')?.color, isNull);
  });

  testWidgets('morceau courant en pause : couleur primaire, sans indicateur', (
    tester,
  ) async {
    await pumpTile(
      tester,
      SongTile(song: buildSong(title: 'Aurore'), isCurrent: true),
    );

    expect(tester.widget<ListTile>(find.byType(ListTile)).selected, isTrue);
    expect(titleStyle(tester, 'Aurore')?.fontWeight, FontWeight.bold);
    expect(titleStyle(tester, 'Aurore')?.color, primary(tester));
    expect(find.byType(PulsingBarsWidget), findsNothing);
  });

  testWidgets('morceau courant en lecture : indicateur animé en primaire', (
    tester,
  ) async {
    await pumpTile(
      tester,
      SongTile(
        song: buildSong(title: 'Aurore'),
        isCurrent: true,
        isPlaying: true,
      ),
    );

    final bars = tester.widget<PulsingBarsWidget>(
      find.byType(PulsingBarsWidget),
    );
    expect(bars.color, primary(tester));
    expect(bars.size, 28);
  });

  testWidgets('isPlaying sans isCurrent : aucun indicateur', (tester) async {
    await pumpTile(
      tester,
      SongTile(song: buildSong(title: 'Aurore'), isPlaying: true),
    );

    expect(find.byType(PulsingBarsWidget), findsNothing);
  });

  testWidgets('le trailing fourni remplace l\'indicateur', (tester) async {
    await pumpTile(
      tester,
      SongTile(
        song: buildSong(title: 'Aurore'),
        isCurrent: true,
        isPlaying: true,
        trailing: const Icon(Icons.favorite),
      ),
    );

    expect(find.byIcon(Icons.favorite), findsOneWidget);
    expect(find.byType(PulsingBarsWidget), findsNothing);
  });

  testWidgets('onTap et onLongPress sont déclenchés séparément', (
    tester,
  ) async {
    var taps = 0;
    var longPresses = 0;
    await pumpTile(
      tester,
      SongTile(
        song: buildSong(title: 'Aurore'),
        onTap: () => taps++,
        onLongPress: () => longPresses++,
      ),
    );

    await tester.tap(find.byType(SongTile));
    expect((taps, longPresses), (1, 0));

    await tester.longPress(find.byType(SongTile));
    expect((taps, longPresses), (1, 1));
  });

  testWidgets('un titre et un artiste très longs sont tronqués sur une ligne', (
    tester,
  ) async {
    await pumpTile(
      tester,
      SongTile(
        song: buildSong(title: 'Très ' * 60, artist: 'Lumen ' * 60),
      ),
    );

    final texts = tester.widgetList<Text>(
      find.descendant(of: find.byType(ListTile), matching: find.byType(Text)),
    );
    expect(texts, hasLength(2));
    for (final text in texts) {
      expect(text.maxLines, 1);
      expect(text.overflow, TextOverflow.ellipsis);
    }
    expect(tester.takeException(), isNull);
  });
}
