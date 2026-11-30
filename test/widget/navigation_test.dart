import 'dart:async';

import 'package:audio_player/database/database_helper.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/pages/play_list_page.dart';
import 'package:audio_player/pages/player_screen.dart';
import 'package:audio_player/pages/playlists_page.dart';
import 'package:audio_player/services/favorites_service.dart';
import 'package:audio_player/utils/lrc_parser.dart';
import 'package:audio_player/widget/common/artwork_thumbnail.dart';
import 'package:audio_player/widget/mini_player_widget.dart';
import 'package:audio_player/widget/nav_bar_widget.dart';
import 'package:audio_player/widget/player/lyrics_view.dart';
import 'package:audio_player/widget/player/player_header.dart';
import 'package:audio_player/widget/playback_options/playback_options_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../factories/song_factory.dart';
import '../helpers/player_harness.dart';
import '../helpers/widget_harness.dart';

void main() {
  late WidgetHarness h;
  late int systemExits;

  setUpAll(() {
    registerAudioFallbacks();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    FavoritesService.resetCache();
    h = WidgetHarness(
      duration: const Duration(minutes: 3, seconds: 45),
      position: const Duration(minutes: 1, seconds: 23),
    );
    systemExits = 0;
  });

  tearDown(() async {
    await h.dispose();
    await DatabaseHelper.resetForTest();
  });

  Future<void> pumpNav(WidgetTester tester, {List<Song>? songs}) async {
    useSmallScreen(tester);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') systemExits++;
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.runAsync(() async {
      await DatabaseHelper.resetForTest();
      await DatabaseHelper.openForTest(inMemoryDatabasePath);
    });
    if (songs != null) await h.load(tester, songs);
    await pumpApp(tester, const NavBarWidget());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await settleArtwork(tester);
  }

  Future<void> settleRoute(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> openPlayer(WidgetTester tester) async {
    await tester.tap(find.byType(MiniPlayerWidget));
    await settleRoute(tester);
  }

  Future<void> systemBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settleRoute(tester);
  }

  NavigatorState navigator(WidgetTester tester) =>
      tester.state<NavigatorState>(find.byType(Navigator).first);

  void expectIdleGesture(WidgetTester tester) =>
      expect(navigator(tester).userGestureInProgress, isFalse);

  int selectedTab(WidgetTester tester) =>
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

  testWidgets('démarre sur Bibliothèque, avec deux onglets', (tester) async {
    await pumpNav(tester);

    expect(selectedTab(tester), 0);
    expect(find.byType(NavigationDestination), findsNWidgets(2));
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Bibliothèque'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Playlists'),
      ),
      findsOneWidget,
    );
    expect(find.text('Thème'), findsNothing);
    expect(find.text('Lecture'), findsNothing);
    expect(find.byType(PlayListPage), findsOneWidget);
    expect(find.byType(PlaylistsPage), findsNothing);
  });

  testWidgets('file vide : aucun mini-player, sur aucun onglet', (
    tester,
  ) async {
    await pumpNav(tester);
    expect(find.byType(MiniPlayerWidget), findsNothing);

    await tester.tap(find.text('Playlists'));
    await tester.pump();

    expect(selectedTab(tester), 1);
    expect(find.byType(MiniPlayerWidget), findsNothing);
  });

  testWidgets('file non vide : mini-player sur les deux onglets', (
    tester,
  ) async {
    await pumpNav(tester, songs: buildSongs(3));
    expect(find.byType(MiniPlayerWidget), findsOneWidget);

    await tester.tap(find.text('Playlists'));
    await tester.pump();

    expect(find.byType(PlaylistsPage), findsOneWidget);
    expect(find.byType(MiniPlayerWidget), findsOneWidget);
  });

  testWidgets('le bouton flottant ne recouvre pas le mini-player', (
    tester,
  ) async {
    await pumpNav(tester, songs: buildSongs(3));

    final fab = tester.getRect(find.byType(FloatingActionButton));
    final mini = tester.getRect(find.byType(MiniPlayerWidget));

    expect(fab.bottom, lessThanOrEqualTo(mini.top));
  });

  testWidgets('un appui sur le mini-player ouvre le lecteur', (tester) async {
    await pumpNav(tester, songs: buildSongs(3));
    expect(find.byType(PlayerScreen), findsNothing);

    await openPlayer(tester);

    expect(find.byType(PlayerScreen), findsOneWidget);
  });

  testWidgets(
    'un glissement vers le haut sur le mini-player ouvre le lecteur',
    (tester) async {
      await pumpNav(tester, songs: buildSongs(3));

      await tester.fling(
        find.byType(MiniPlayerWidget),
        const Offset(0, -200),
        1000,
      );
      await settleRoute(tester);

      expect(find.byType(PlayerScreen), findsOneWidget);
    },
  );

  testWidgets('deux appuis rapides n\'ouvrent qu\'un seul lecteur', (
    tester,
  ) async {
    await pumpNav(tester, songs: buildSongs(3));

    await tester.tap(find.byType(MiniPlayerWidget));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byType(MiniPlayerWidget), warnIfMissed: false);
    await settleRoute(tester);

    expect(find.byType(PlayerScreen), findsOneWidget);
    await systemBack(tester);
    expect(find.byType(PlayerScreen), findsNothing);
    expect(find.byType(NavBarWidget), findsOneWidget);
  });

  group('fermeture du lecteur', () {
    testWidgets('Retour ferme le lecteur sans quitter l\'application', (
      tester,
    ) async {
      await pumpNav(tester, songs: buildSongs(3));
      await openPlayer(tester);

      await systemBack(tester);

      expect(find.byType(PlayerScreen), findsNothing);
      expect(find.byType(NavBarWidget), findsOneWidget);
      expect(systemExits, 0);
    });

    testWidgets('le chevron « Fermer le lecteur » ferme le lecteur', (
      tester,
    ) async {
      await pumpNav(tester, songs: buildSongs(3));
      await openPlayer(tester);

      await tester.tap(find.byTooltip('Fermer le lecteur'));
      await settleRoute(tester);

      expect(find.byType(PlayerScreen), findsNothing);
    });

    testWidgets('l\'action sémantique « Fermer le lecteur » ferme le lecteur', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpNav(tester, songs: buildSongs(3));
      await openPlayer(tester);

      final data = tester
          .getSemantics(find.bySemanticsLabel('En cours de lecture'))
          .getSemanticsData();
      final actions = [
        for (final id in data.customSemanticsActionIds!)
          CustomSemanticsAction.getAction(id)!,
      ];
      expect(actions.map((a) => a.label), ['Fermer le lecteur']);

      tester.semantics.performAction(
        find.semantics.byLabel('En cours de lecture'),
        SemanticsAction.customAction,
        args: CustomSemanticsAction.getIdentifier(actions.single),
      );
      await settleRoute(tester);

      expect(find.byType(PlayerScreen), findsNothing);
      handle.dispose();
    });

    testWidgets('un glissement rapide vers le bas sur la jaquette ferme', (
      tester,
    ) async {
      await pumpNav(tester, songs: buildSongs(3));
      await openPlayer(tester);

      await tester.fling(
        find.byType(ArtworkThumbnail).last,
        const Offset(0, 150),
        1500,
      );
      await settleRoute(tester);

      expect(find.byType(PlayerScreen), findsNothing);
      expectIdleGesture(tester);
    });

    testWidgets('un glissement lent au-delà de 25 % ferme', (tester) async {
      await pumpNav(tester, songs: buildSongs(3));
      await openPlayer(tester);

      await tester.timedDrag(
        find.byType(ArtworkThumbnail).last,
        const Offset(0, 250),
        const Duration(seconds: 5),
      );
      await settleRoute(tester);

      expect(find.byType(PlayerScreen), findsNothing);
      expectIdleGesture(tester);
    });

    testWidgets('un glissement lent en deçà de 25 % revient en place', (
      tester,
    ) async {
      await pumpNav(tester, songs: buildSongs(3));
      await openPlayer(tester);
      final before = tester.getTopLeft(find.byType(PlayerScreen));

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(ArtworkThumbnail).last),
      );
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 60));
      await tester.pump(const Duration(milliseconds: 600));

      final dragged = tester.getTopLeft(find.byType(PlayerScreen));
      expect(dragged.dy, inInclusiveRange(before.dy + 40, before.dy + 100));

      await gesture.up();
      await settleRoute(tester);

      expect(find.byType(PlayerScreen), findsOneWidget);
      expect(tester.getTopLeft(find.byType(PlayerScreen)), before);
      expectIdleGesture(tester);
    });

    testWidgets('un glissement vers le bas sur l\'en-tête ferme', (
      tester,
    ) async {
      await pumpNav(tester, songs: buildSongs(3));
      await openPlayer(tester);

      await tester.fling(find.byType(PlayerHeader), const Offset(0, 200), 1500);
      await settleRoute(tester);

      expect(find.byType(PlayerScreen), findsNothing);
      expectIdleGesture(tester);
    });

    group('geste de fermeture interrompu', () {
      Future<TestGesture> dragHeader(WidgetTester tester) async {
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(PlayerHeader)),
        );
        await gesture.moveBy(const Offset(0, 30));
        await tester.pump();
        await gesture.moveBy(const Offset(0, 30));
        await tester.pump();
        expect(navigator(tester).userGestureInProgress, isTrue);
        return gesture;
      }

      testWidgets('la rotation en plein glissement ne fige pas l\'appli', (
        tester,
      ) async {
        await pumpNav(tester, songs: buildSongs(3));
        await openPlayer(tester);
        final gesture = await dragHeader(tester);

        tester.view.physicalSize = const Size(640, 360);
        await tester.pump();
        await gesture.up();
        await settleRoute(tester);

        expectIdleGesture(tester);
        expect(find.byType(PlayerScreen), findsOneWidget);
        expect(tester.getTopLeft(find.byType(PlayerScreen)).dy, 0);

        await tester.tap(find.byTooltip('Fermer le lecteur'));
        await settleRoute(tester);

        expect(find.byType(PlayerScreen), findsNothing);
        expectIdleGesture(tester);
      });

      testWidgets('Retour pendant un glissement vers le bas ferme la route', (
        tester,
      ) async {
        await pumpNav(tester, songs: buildSongs(3));
        await openPlayer(tester);
        final gesture = await dragHeader(tester);

        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 50));
        await gesture.moveBy(const Offset(0, 200));
        await tester.pump();
        await gesture.up();
        await settleRoute(tester);

        expect(find.byType(PlayerScreen), findsNothing);
        expect(find.byType(NavBarWidget), findsOneWidget);
        expectIdleGesture(tester);
        expect(systemExits, 0);
      });

      testWidgets('Retour pendant un glissement vers le haut ferme aussi', (
        tester,
      ) async {
        await pumpNav(tester, songs: buildSongs(3));
        await openPlayer(tester);
        final gesture = await dragHeader(tester);

        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 50));
        await gesture.moveBy(const Offset(0, -60));
        await tester.pump();
        await gesture.up();
        await settleRoute(tester);

        expect(find.byType(PlayerScreen), findsNothing);
        expectIdleGesture(tester);
      });
    });

    testWidgets('un glissement sur la barre de progression ne ferme pas', (
      tester,
    ) async {
      await pumpNav(tester, songs: buildSongs(3));
      await openPlayer(tester);

      await tester.fling(find.byType(Slider), const Offset(0, 300), 2000);
      await settleRoute(tester);

      expect(find.byType(PlayerScreen), findsOneWidget);
    });

    testWidgets('un glissement sur les paroles ne ferme pas', (tester) async {
      final lyrics = [
        for (var i = 0; i < 30; i++)
          LrcLine(
            timestamp: Duration(seconds: i),
            text: 'Ligne $i',
          ),
      ];
      await pumpNav(
        tester,
        songs: [
          Song(path: '/musique/l.mp3', title: 'Avec paroles', lyrics: lyrics),
        ],
      );
      await openPlayer(tester);
      await tester.tap(find.text('Paroles'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(LyricsView), findsOneWidget);

      await tester.fling(find.byType(LyricsView), const Offset(0, 250), 2000);
      await settleRoute(tester);
      await tester.drag(find.byType(LyricsView), const Offset(0, 250));
      await settleRoute(tester);

      expect(find.byType(PlayerScreen), findsOneWidget);
      expect(find.byType(LyricsView), findsOneWidget);
    });

    testWidgets(
      'la file vidée avec l\'égaliseur ouvert retire le lecteur seul',
      (tester) async {
        await pumpNav(tester, songs: [buildSong(title: 'Seul')]);
        await openPlayer(tester);
        unawaited(
          navigator(tester).push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('Égaliseur')),
            ),
          ),
        );
        await settleRoute(tester);
        expect(find.text('Égaliseur'), findsOneWidget);

        await tester.runAsync(() => h.service.removeAt(0));
        await settleRoute(tester);

        expect(find.byType(PlayerScreen), findsNothing);
        expect(find.text('Égaliseur'), findsOneWidget);

        await systemBack(tester);
        expect(find.text('Égaliseur'), findsNothing);
        expect(find.byType(NavBarWidget), findsOneWidget);
        expect(selectedTab(tester), 0);
        expect(systemExits, 0);
      },
    );

    testWidgets('la file vidée pendant que le lecteur est ouvert le ferme', (
      tester,
    ) async {
      await pumpNav(tester, songs: [buildSong(title: 'Seul')]);
      await openPlayer(tester);

      await tester.runAsync(() => h.service.removeAt(0));
      await settleRoute(tester);

      expect(find.byType(PlayerScreen), findsNothing);
      expect(find.byType(NavBarWidget), findsOneWidget);
      expect(find.byType(MiniPlayerWidget), findsNothing);
      expect(systemExits, 0);
    });
  });

  group('bouton Retour sur les onglets', () {
    testWidgets('depuis Playlists : Bibliothèque, puis quitte l\'application', (
      tester,
    ) async {
      await pumpNav(tester, songs: buildSongs(3));
      await tester.tap(find.text('Playlists'));
      await tester.pump();
      expect(selectedTab(tester), 1);

      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(selectedTab(tester), 0);
      expect(find.byType(PlayListPage), findsOneWidget);
      expect(systemExits, 0);

      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(systemExits, 1);
    });

    testWidgets('Retour depuis Playlists n\'ouvre pas la recherche', (
      tester,
    ) async {
      await pumpNav(tester, songs: buildSongs(3));
      await tester.tap(find.text('Playlists'));
      await tester.pump();

      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(selectedTab(tester), 0);
      expect(find.byType(TextField), findsNothing);
      expect(find.byTooltip('Rechercher'), findsOneWidget);
    });

    testWidgets('depuis Bibliothèque : quitte l\'application', (tester) async {
      await pumpNav(tester);

      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(systemExits, 1);
    });
  });

  testWidgets('un favori posé dans le lecteur apparaît dans la Bibliothèque', (
    tester,
  ) async {
    await pumpNav(tester, songs: buildSongs(3));
    expect(find.byIcon(Icons.favorite), findsNothing);
    await openPlayer(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(PlayerScreen),
        matching: find.byTooltip('Favori'),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    await systemBack(tester);

    expect(FavoritesService.favorites.value, {'/musique/s0.mp3'});
    expect(find.byIcon(Icons.favorite), findsOneWidget);
  });

  group('état conservé', () {
    String? optionsValue(WidgetTester tester) => tester
        .getSemantics(find.byTooltip('Options de lecture'))
        .getSemanticsData()
        .value;

    testWidgets(
      'minuterie et boucle A-B survivent à la fermeture du lecteur, badge compris',
      (tester) async {
        final handle = tester.ensureSemantics();
        await pumpNav(tester, songs: buildSongs(3));
        await openPlayer(tester);
        expect(optionsValue(tester), isEmpty);
        expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, false);

        h.service.sleepTimer.start(const Duration(minutes: 15));
        h.service.abLoop.setStart(const Duration(seconds: 10));
        h.service.abLoop.setEnd(const Duration(seconds: 20));
        await tester.pump();
        expect(optionsValue(tester), PlaybackOptionsButton.activeLabel);

        await systemBack(tester);
        expect(find.byType(PlayerScreen), findsNothing);
        await openPlayer(tester);

        expect(h.service.sleepTimer.deadline.value, isNotNull);
        expect(h.service.abLoop.loop.value?.start, const Duration(seconds: 10));
        expect(h.service.abLoop.loop.value?.end, const Duration(seconds: 20));
        expect(optionsValue(tester), PlaybackOptionsButton.activeLabel);
        expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, true);

        h.service.sleepTimer.cancel();
        handle.dispose();
      },
    );
  });
}
