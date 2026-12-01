import 'dart:async';

import 'package:audio_player/database/database_helper.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/pages/library_page.dart';
import 'package:audio_player/services/favorites_service.dart';
import 'package:audio_player/services/theme_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../factories/song_factory.dart';
import '../../helpers/database_fixture.dart';
import '../../helpers/player_harness.dart';
import '../../helpers/widget_harness.dart';

void main() {
  late WidgetHarness h;
  late List<MethodCall> pickerCalls;
  late List<String> platformCalls;

  const pickerChannel = MethodChannel('miguelruivo.flutter.plugins.filepicker');

  setUpAll(registerAudioFallbacks);

  setUp(() {
    h = WidgetHarness();
    FavoritesService.resetCache();
    themeModeNotifier.value = ThemeMode.dark;

    pickerCalls = [];
    platformCalls = [];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pickerChannel, (call) async {
      pickerCalls.add(call);
      return null;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      platformCalls.add(call.method);
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(pickerChannel, null);
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });
  });

  tearDown(() => h.dispose());

  Future<void> pumpPage(
    WidgetTester tester, {
    List<Song>? songs,
    int index = 0,
    double textScale = 1,
    bool tickerEnabled = true,
  }) async {
    useSmallScreen(tester);
    if (songs != null) await h.load(tester, songs, index: index);
    await pumpApp(
      tester,
      TickerMode(enabled: tickerEnabled, child: const LibraryPage()),
      textScale: textScale,
    );
    await settleArtwork(tester);
  }

  Future<void> openSearch(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Rechercher'));
    await tester.pump();
  }

  Future<void> typeQuery(WidgetTester tester, String query) async {
    await tester.enterText(find.byType(TextField), query);
    await tester.pump();
  }

  Future<void> pressBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pump();
  }

  List<Song> songsWithAlbums() => [
    buildSong(
      path: '/musique/c.mp3',
      title: 'Charlie',
      album: 'Zèbre',
      trackNumber: 1,
    ),
    buildSong(
      path: '/musique/a.mp3',
      title: 'Alpha',
      album: 'Abbey',
      trackNumber: 2,
    ),
    buildSong(
      path: '/musique/b.mp3',
      title: 'Bravo',
      album: 'Abbey',
      trackNumber: 1,
    ),
    buildSong(path: '/musique/d.mp3', title: 'Delta'),
  ];

  List<String> displayedTitles(WidgetTester tester) => [
    for (final tile in tester.widgetList<ListTile>(find.byType(ListTile)))
      (tile.title! as Text).data!,
  ];

  group('bibliothèque vide', () {
    testWidgets('titre « Bibliothèque » et état vide', (tester) async {
      await pumpPage(tester);

      expect(find.text('Bibliothèque'), findsOneWidget);
      expect(find.text('Ma Playlist'), findsNothing);
      expect(find.text('Aucun dossier chargé'), findsOneWidget);
      expect(find.text('Choisir un dossier'), findsOneWidget);
    });

    testWidgets('« Choisir un dossier » ouvre le sélecteur de dossier', (
      tester,
    ) async {
      await pumpPage(tester);

      await tester.tap(find.text('Choisir un dossier'));
      await tester.pumpAndSettle();

      expect(pickerCalls.map((c) => c.method), ['dir']);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('le menu thème reste accessible', (tester) async {
      await pumpPage(tester);

      await tester.tap(find.byTooltip('Thème'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clair'));
      await tester.pumpAndSettle();

      expect(themeModeNotifier.value, ThemeMode.light);
    });

    testWidgets('aucun débordement avec un texte à 200 %', (tester) async {
      await pumpPage(tester, textScale: 2);

      expect(find.text('Choisir un dossier'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('liste', () {
    testWidgets('pas de contrôles de lecture en tête de liste', (tester) async {
      await pumpPage(tester, songs: buildSongs(3));

      expect(find.byTooltip('Lecture'), findsNothing);
      expect(find.byTooltip('Pause'), findsNothing);
      expect(find.byTooltip('Morceau suivant'), findsNothing);
    });

    testWidgets('« Artiste inconnu » pour un artiste null ou blanc', (
      tester,
    ) async {
      await pumpPage(
        tester,
        songs: [
          buildSong(path: '/m/a.mp3', title: 'Sans artiste'),
          buildSong(path: '/m/b.mp3', title: 'Artiste blanc', artist: '  '),
          buildSong(path: '/m/c.mp3', title: 'Avec artiste', artist: 'Queen'),
        ],
      );

      expect(find.text('Artiste inconnu'), findsNWidgets(2));
      expect(find.text('Queen'), findsOneWidget);
    });

    testWidgets('tri « Par album » : albums, pistes, sans album en dernier', (
      tester,
    ) async {
      await pumpPage(tester, songs: songsWithAlbums());

      await tester.tap(find.byTooltip('Trier'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Par album'));
      await tester.pumpAndSettle();

      expect(displayedTitles(tester), ['Bravo', 'Alpha', 'Charlie', 'Delta']);
    });
  });

  testWidgets('le menu de tri annonce cochée la seule option courante', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpPage(tester, songs: songsWithAlbums());

    Future<void> expectChecked(String current) async {
      await tester.tap(find.byTooltip('Trier'));
      await tester.pumpAndSettle();
      for (final label in [
        'Ordre de chargement',
        'Par titre',
        'Par artiste',
        'Par album',
      ]) {
        final data = tester.getSemantics(find.text(label)).getSemanticsData();
        expect(
          data.flagsCollection.isChecked,
          label == current ? isTrue : isFalse,
          reason: label,
        );
      }
    }

    await expectChecked('Ordre de chargement');
    await tester.tap(find.text('Par titre'));
    await tester.pumpAndSettle();
    await expectChecked('Par titre');
    handle.dispose();
  });

  group('recherche et Retour', () {
    testWidgets('Retour ferme la recherche et vide la requête sans quitter', (
      tester,
    ) async {
      await pumpPage(tester, songs: buildSongs(5));
      await openSearch(tester);
      await typeQuery(tester, 'Titre 3');
      expect(find.byType(ListTile), findsOneWidget);

      await pressBack(tester);

      expect(find.byType(TextField), findsNothing);
      expect(find.byType(ListTile), findsNWidgets(5));
      expect(platformCalls, isNot(contains('SystemNavigator.pop')));
    });

    testWidgets('sans recherche ouverte : Retour quitte', (tester) async {
      await pumpPage(tester, songs: buildSongs(3));

      await pressBack(tester);

      expect(platformCalls, contains('SystemNavigator.pop'));
    });

    testWidgets('recherche ouverte mais page hors écran : Retour inchangé', (
      tester,
    ) async {
      await pumpPage(tester, songs: buildSongs(3));
      await openSearch(tester);
      await pumpApp(
        tester,
        const TickerMode(enabled: false, child: LibraryPage()),
      );
      await tester.pump();
      expect(find.byType(TextField), findsOneWidget);

      await pressBack(tester);

      expect(find.byType(TextField), findsOneWidget);
      expect(platformCalls, contains('SystemNavigator.pop'));
    });

    testWidgets('page redevenue visible : Retour ferme la recherche', (
      tester,
    ) async {
      await pumpPage(tester, songs: buildSongs(3));
      await openSearch(tester);
      await pumpApp(
        tester,
        const TickerMode(enabled: false, child: LibraryPage()),
      );
      await pumpApp(
        tester,
        const TickerMode(enabled: true, child: LibraryPage()),
      );
      await tester.pump();

      await pressBack(tester);

      expect(find.byType(TextField), findsNothing);
      expect(platformCalls, isNot(contains('SystemNavigator.pop')));
    });
  });

  group('« Aucun résultat »', () {
    testWidgets('recherche sans résultat : bouton « Effacer les filtres »', (
      tester,
    ) async {
      await pumpPage(tester, songs: buildSongs(3));
      await openSearch(tester);
      await typeQuery(tester, 'introuvable');

      expect(find.text('Aucun résultat'), findsOneWidget);
      expect(find.text('Effacer les filtres'), findsOneWidget);
      expect(find.byType(ListTile), findsNothing);
    });

    testWidgets('« Effacer les filtres » vide la recherche et la ferme', (
      tester,
    ) async {
      await pumpPage(tester, songs: buildSongs(3));
      await openSearch(tester);
      await typeQuery(tester, 'introuvable');

      await tester.tap(find.text('Effacer les filtres'));
      await tester.pump();

      expect(find.byType(TextField), findsNothing);
      expect(find.text('Aucun résultat'), findsNothing);
      expect(find.byType(ListTile), findsNWidgets(3));
    });

    testWidgets('« Effacer les filtres » désactive « Favoris uniquement »', (
      tester,
    ) async {
      await pumpPage(tester, songs: buildSongs(3));
      await tester.tap(find.byTooltip('Favoris uniquement'));
      await tester.pump();
      expect(find.text('Aucun résultat'), findsOneWidget);

      await tester.tap(find.text('Effacer les filtres'));
      await tester.pump();

      expect(find.text('Aucun résultat'), findsNothing);
      expect(find.byType(ListTile), findsNWidgets(3));
      expect(find.byIcon(Icons.favorite), findsNothing);
    });

    testWidgets('aucun débordement avec un texte à 200 %', (tester) async {
      await pumpPage(tester, songs: buildSongs(3), textScale: 2);
      await tester.tap(find.byTooltip('Favoris uniquement'));
      await tester.pump();

      expect(find.text('Effacer les filtres'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('menu « ⋮ » des lignes', () {
    String optionsTooltip(int i) => 'Options de « Titre $i »';

    testWidgets('un bouton nommé par ligne, cible de 48 dp', (tester) async {
      await pumpPage(tester, songs: buildSongs(3));

      for (var i = 0; i < 3; i++) {
        expect(find.byTooltip(optionsTooltip(i)), findsOneWidget);
        expect(
          tester.getSize(find.byTooltip(optionsTooltip(i))),
          const Size(48, 48),
        );
      }
    });

    testWidgets('cinq actions proposées', (tester) async {
      await pumpPage(tester, songs: buildSongs(3));

      await tester.tap(find.byTooltip(optionsTooltip(1)));
      await tester.pumpAndSettle();

      expect(find.text('Lire ensuite'), findsOneWidget);
      expect(find.text('Ajouter à la file'), findsOneWidget);
      expect(find.text('Ajouter à une playlist'), findsOneWidget);
      expect(find.text('Ajouter aux favoris'), findsOneWidget);
      expect(find.text('Retirer'), findsOneWidget);
    });

    Future<void> choose(WidgetTester tester, int row, String label) async {
      await tester.tap(find.byTooltip(optionsTooltip(row)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      await settleService(tester);
    }

    testWidgets(
      '« Lire ensuite » : joué juste après le courant, avec message',
      (tester) async {
        final songs = buildSongs(4);
        await pumpPage(tester, songs: songs);

        await choose(tester, 3, 'Lire ensuite');

        expect(find.text('« Titre 3 » sera lu ensuite'), findsOneWidget);
        expect(h.service.queue.value, [songs[0], songs[3], songs[1], songs[2]]);
        expect(displayedTitles(tester), [
          'Titre 0',
          'Titre 3',
          'Titre 1',
          'Titre 2',
        ]);
        verify(() => h.player.moveAudioSource(3, 1)).called(1);
      },
    );

    testWidgets('« Ajouter à la file » : déplacé en fin, avec message', (
      tester,
    ) async {
      final songs = buildSongs(4);
      await pumpPage(tester, songs: songs, index: 1);

      await choose(tester, 0, 'Ajouter à la file');

      expect(
        find.text("« Titre 0 » ajouté à la file d'attente"),
        findsOneWidget,
      );
      expect(h.service.queue.value, [songs[1], songs[2], songs[3], songs[0]]);
      expect(h.service.currentSong, songs[1]);
    });

    for (final action in ['Lire ensuite', 'Ajouter à la file']) {
      testWidgets(
        '« $action » sur le morceau courant : message, file intacte',
        (tester) async {
          final songs = buildSongs(3);
          await pumpPage(tester, songs: songs, index: 1);
          final queue = h.service.queue.value;
          clearInteractions(h.player);

          await choose(tester, 1, action);

          expect(
            find.text('« Titre 1 » est en cours de lecture'),
            findsOneWidget,
          );
          expect(h.service.queue.value, same(queue));
          verifyNever(() => h.player.moveAudioSource(any(), any()));
          verifyNever(() => h.player.insertAudioSource(any(), any()));
        },
      );
    }

    testWidgets('un nouveau message remplace le précédent', (tester) async {
      await pumpPage(tester, songs: buildSongs(4));

      await choose(tester, 3, 'Lire ensuite');
      await choose(tester, 2, 'Ajouter à la file');

      expect(find.text('« Titre 3 » sera lu ensuite'), findsNothing);
      expect(
        find.text("« Titre 2 » ajouté à la file d'attente"),
        findsOneWidget,
      );
    });

    testWidgets('« Ajouter aux favoris » puis « Retirer des favoris »', (
      tester,
    ) async {
      await pumpPage(tester, songs: buildSongs(3));

      await tester.tap(find.byTooltip(optionsTooltip(1)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajouter aux favoris'));
      await tester.pumpAndSettle();

      expect(FavoritesService.favorites.value, {'/musique/s1.mp3'});

      await tester.tap(find.byTooltip(optionsTooltip(1)));
      await tester.pumpAndSettle();
      expect(find.text('Ajouter aux favoris'), findsNothing);
      await tester.tap(find.text('Retirer des favoris'));
      await tester.pumpAndSettle();

      expect(FavoritesService.favorites.value, isEmpty);
    });

    testWidgets('« Retirer » supprime le morceau, avec annulation', (
      tester,
    ) async {
      await pumpPage(tester, songs: buildSongs(3));

      await tester.tap(find.byTooltip(optionsTooltip(1)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retirer'));
      await tester.pumpAndSettle();

      expect(find.text('« Titre 1 » supprimé'), findsOneWidget);
      expect(find.text('Annuler'), findsOneWidget);
      expect(displayedTitles(tester), ['Titre 0', 'Titre 2']);

      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();

      expect(displayedTitles(tester), ['Titre 0', 'Titre 1', 'Titre 2']);
    });

    testWidgets("glisser pendant le chargement d'une autre file : refusé, sans "
        'message ni doublon', (tester) async {
      await pumpPage(tester, songs: buildSongs(3));
      final gate = Completer<Duration?>();
      when(
        () => h.player.setAudioSources(
          any(),
          initialIndex: any(named: 'initialIndex'),
          initialPosition: any(named: 'initialPosition'),
          shuffleOrder: any(named: 'shuffleOrder'),
        ),
      ).thenAnswer((_) => gate.future);
      final next = buildSongs(2);
      final loading = h.service.loadQueue(next);
      await tester.runAsync(pumpEventQueue);

      await tester.drag(find.byType(ListTile).at(1), const Offset(-600, 0));
      await tester.pumpAndSettle();

      expect(displayedTitles(tester), ['Titre 0', 'Titre 1', 'Titre 2']);
      expect(find.textContaining('supprimé'), findsNothing);
      expect(find.text('Annuler'), findsNothing);
      verifyNever(() => h.player.removeAudioSourceAt(any()));

      gate.complete(null);
      await tester.runAsync(() => loading);
      await tester.pumpAndSettle();

      expect(h.service.queue.value, next);
      expect(displayedTitles(tester), ['Titre 0', 'Titre 1']);
    });

    testWidgets('« Ajouter à une playlist » sans playlist : message', (
      tester,
    ) async {
      await openInMemoryDatabase(tester);
      addTearDown(DatabaseHelper.resetForTest);
      await pumpPage(tester, songs: buildSongs(2));

      await tester.tap(find.byTooltip(optionsTooltip(0)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajouter à une playlist'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();

      expect(
        find.text("Créez d'abord une playlist dans l'onglet Playlists"),
        findsOneWidget,
      );
    });
  });

  group('favoris synchronisés', () {
    testWidgets('un favori ajouté ailleurs apparaît dans la liste', (
      tester,
    ) async {
      await pumpPage(tester, songs: buildSongs(3));
      expect(find.byIcon(Icons.favorite), findsNothing);

      await tester.runAsync(() => FavoritesService.toggle('/musique/s2.mp3'));
      await tester.pump();

      expect(find.byIcon(Icons.favorite), findsOneWidget);
    });

    testWidgets('« Favoris uniquement » suit les changements en direct', (
      tester,
    ) async {
      await pumpPage(tester, songs: buildSongs(3));
      await tester.tap(find.byTooltip('Favoris uniquement'));
      await tester.pump();
      expect(find.text('Aucun résultat'), findsOneWidget);

      await tester.runAsync(() => FavoritesService.toggle('/musique/s0.mp3'));
      await tester.pump();

      expect(displayedTitles(tester), ['Titre 0']);
    });

    testWidgets('le cœur de la ligne bascule le favori', (tester) async {
      await pumpPage(tester, songs: buildSongs(2));

      await tester.tap(find.byTooltip('Favori').first);
      await tester.pump();

      expect(FavoritesService.favorites.value, {'/musique/s0.mp3'});
      expect(find.byIcon(Icons.favorite), findsOneWidget);
    });

    testWidgets('favoris enregistrés relus au premier affichage', (
      tester,
    ) async {
      await pumpPage(tester, songs: buildSongs(3));
      SharedPreferences.setMockInitialValues({
        'favorites': ['/musique/s1.mp3'],
      });
      FavoritesService.resetCache();
      await tester.runAsync(FavoritesService.getAll);
      await tester.pump();

      expect(find.byIcon(Icons.favorite), findsOneWidget);
    });
  });

  group('guidelines', () {
    Future<void> expectGuidelines(WidgetTester tester) async {
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    }

    testWidgets('bibliothèque avec le menu : cibles, libellés, contraste', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpPage(tester, songs: buildSongs(4), index: 1);

      await expectGuidelines(tester);
      handle.dispose();
    });

    testWidgets('menu de ligne ouvert : cibles, libellés, contraste', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpPage(tester, songs: buildSongs(4), index: 1);
      await tester.tap(find.byTooltip('Options de « Titre 2 »'));
      await tester.pumpAndSettle();

      await expectGuidelines(tester);
      handle.dispose();
    });

    testWidgets('bibliothèque vide : cibles, libellés, contraste', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpPage(tester);

      await expectGuidelines(tester);
      handle.dispose();
    });

    testWidgets('texte à 200 % : lignes avec menu sans débordement', (
      tester,
    ) async {
      await pumpPage(tester, songs: buildSongs(4), textScale: 2);

      expect(tester.takeException(), isNull);
    });
  });
}
