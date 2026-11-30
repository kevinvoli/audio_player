import 'package:audio_player/pages/equalizer_page.dart';
import 'package:audio_player/pages/home_page.dart';
import 'package:audio_player/pages/play_list_page.dart';
import 'package:audio_player/services/equalizer_service.dart';
import 'package:audio_player/widget/mini_player_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../factories/song_factory.dart';
import '../helpers/equalizer_fixture.dart';
import '../helpers/player_harness.dart';
import '../helpers/widget_harness.dart';

void main() {
  late WidgetHarness h;

  setUpAll(registerAudioFallbacks);

  setUp(() {
    h = WidgetHarness(
      duration: const Duration(minutes: 3, seconds: 45),
      position: const Duration(minutes: 1, seconds: 23),
    );
  });

  tearDown(() => h.dispose());

  Future<void> pumpLarge(WidgetTester tester, Widget home) async {
    useSmallScreen(tester);
    await pumpApp(tester, home, textScale: 2);
    await settleArtwork(tester);
  }

  testWidgets('Home vide : aucun débordement', (tester) async {
    await pumpLarge(tester, const HomePage());

    expect(find.text('Aucune musique chargée'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home avec lecteur chargé : aucun débordement', (tester) async {
    await h.load(tester, buildSongs(3));
    await pumpLarge(tester, const HomePage());

    expect(find.text('Titre 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bibliothèque vide : aucun débordement', (tester) async {
    await pumpLarge(tester, const PlayListPage());

    expect(find.text('Aucun dossier chargé'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bibliothèque avec morceaux : aucun débordement', (tester) async {
    await h.load(tester, buildSongs(5), index: 1);
    await pumpLarge(tester, const PlayListPage());

    expect(find.text('Titre 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mini-player : aucun débordement', (tester) async {
    await h.load(tester, buildSongs(3));
    await pumpLarge(
      tester,
      Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: MiniPlayerWidget(onTap: () {}),
        ),
      ),
    );

    expect(find.byType(MiniPlayerWidget), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('égaliseur', () {
    final equalizer = EqualizerFixture();

    setUp(equalizer.setUp);
    tearDown(equalizer.tearDown);

    testWidgets('chargé : aucun débordement', (tester) async {
      await pumpLarge(tester, EqualizerPage(service: equalizer.service));
      await equalizer.settlePage(tester);

      expect(find.text('Égaliseur activé'), findsOneWidget);
      expect(find.byType(Slider), findsNWidgets(5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('hors Android : aucun débordement', (tester) async {
      await pumpLarge(
        tester,
        EqualizerPage(service: EqualizerService.forTesting(isAndroid: false)),
      );

      expect(
        find.text('Égaliseur disponible sur Android uniquement.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
