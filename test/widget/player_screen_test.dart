import 'dart:async';
import 'dart:math' as math;

import 'package:audio_player/model/song.dart';
import 'package:audio_player/pages/player_screen.dart';
import 'package:audio_player/services/favorites_service.dart';
import 'package:audio_player/theme/app_theme.dart';
import 'package:audio_player/theme/artwork_contrast.dart';
import 'package:audio_player/utils/lrc_parser.dart';
import 'package:audio_player/widget/common/artwork_thumbnail.dart';
import 'package:audio_player/widget/player/artwork_scrim.dart';
import 'package:audio_player/widget/player/lyrics_view.dart';
import 'package:audio_player/widget/player/player_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../factories/song_factory.dart';
import '../helpers/player_harness.dart';
import '../helpers/widget_harness.dart';

void main() {
  late WidgetHarness h;

  setUpAll(registerAudioFallbacks);

  setUp(() {
    FavoritesService.resetCache();
    h = WidgetHarness(
      duration: const Duration(minutes: 3, seconds: 45),
      position: const Duration(minutes: 1, seconds: 23),
    );
  });

  tearDown(() => h.dispose());

  final themes = {'clair': AppTheme.light(), 'sombre': AppTheme.dark()};

  Future<void> pumpPlayer(
    WidgetTester tester, {
    List<Song>? songs,
    ThemeData? theme,
    double textScale = 1,
    bool landscape = false,
  }) async {
    useSmallScreen(tester, landscape: landscape);
    await h.load(tester, songs ?? buildSongs(3));
    await pumpApp(
      tester,
      const PlayerScreen(),
      theme: theme,
      textScale: textScale,
    );
    await settleArtwork(tester);
  }

  Finder bigArtwork() => find.byType(ArtworkThumbnail);

  group('mise en page', () {
    testWidgets('portrait : en-tête, jaquette carrée, titre, contrôles', (
      tester,
    ) async {
      await pumpPlayer(tester);

      final header = tester.getRect(find.byType(PlayerHeader));
      final artwork = tester.getRect(bigArtwork());
      final title = tester.getRect(find.text('Titre 0'));
      final progress = tester.getRect(find.byType(Slider));
      final play = tester.getRect(find.byTooltip('Lecture'));

      expect(find.text('En cours de lecture'), findsOneWidget);
      expect(header.bottom, lessThanOrEqualTo(artwork.top));
      expect(artwork.bottom, lessThanOrEqualTo(title.top));
      expect(title.bottom, lessThanOrEqualTo(progress.top));
      expect(progress.bottom, lessThanOrEqualTo(play.top));
      expect(artwork.width, closeTo(artwork.height, 0.01));
      expect(artwork.center.dx, closeTo(180, 1));
    });

    testWidgets(
      'portrait : côté = min(largeur - 48, hauteur disponible x 0,45)',
      (tester) async {
        await pumpPlayer(tester);

        final available =
            640 - tester.getSize(find.byType(PlayerHeader)).height;
        final expected = math.min(360.0 - 48, available * 0.45);

        expect(tester.getSize(bigArtwork()).width, closeTo(expected, 0.5));
      },
    );

    testWidgets('portrait : la jaquette plafonne à largeur - 48', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(300, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await h.load(tester, buildSongs(2));
      await pumpApp(tester, const PlayerScreen());
      await settleArtwork(tester);

      expect(tester.getSize(bigArtwork()).width, 300 - 48);
    });

    testWidgets(
      'portrait : rangée principale à cinq boutons, lecture à 72 dp',
      (tester) async {
        await pumpPlayer(tester);

        const tooltips = [
          'Lecture aléatoire',
          'Morceau précédent',
          'Lecture',
          'Morceau suivant',
          'Répétition',
        ];
        final centers = [
          for (final tooltip in tooltips)
            tester.getCenter(find.byTooltip(tooltip)),
        ];

        expect(centers.map((c) => c.dy).toSet(), hasLength(1));
        expect(
          centers.map((c) => c.dx).toList(),
          orderedEquals([...centers.map((c) => c.dx)]..sort()),
        );
        expect(
          tester.getSize(find.byTooltip('Lecture')).shortestSide,
          greaterThanOrEqualTo(72),
        );
        expect(find.byTooltip('Fermer le lecteur'), findsOneWidget);
        expect(find.byTooltip('Options de lecture'), findsOneWidget);
      },
    );

    testWidgets('paysage : deux colonnes, jaquette à gauche (~40 %)', (
      tester,
    ) async {
      await pumpPlayer(tester, landscape: true);

      final artwork = tester.getRect(bigArtwork());
      final title = tester.getRect(find.text('Titre 0'));
      final controls = tester.getRect(find.byTooltip('Lecture'));
      final header = tester.getRect(find.byType(PlayerHeader));

      expect(artwork.right, lessThanOrEqualTo(title.left));
      expect(artwork.right, lessThanOrEqualTo(controls.left));
      expect(artwork.right, lessThanOrEqualTo(header.left));
      expect(artwork.width, closeTo(artwork.height, 0.01));
      expect(artwork.width, inInclusiveRange(640 * 0.3, 640 * 0.4));
      expect(tester.takeException(), isNull);
    });

    testWidgets('textScale 2,0 en portrait 360x640 : aucun débordement', (
      tester,
    ) async {
      await pumpPlayer(tester, textScale: 2);

      expect(find.text('Titre 0'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('textScale 2,0 en paysage 640x360 : aucun débordement', (
      tester,
    ) async {
      await pumpPlayer(tester, textScale: 2, landscape: true);

      expect(find.text('Titre 0'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('titre long : une seule ligne, tronquée par une ellipse', (
      tester,
    ) async {
      final longTitle = List.filled(
        30,
        'Un titre vraiment très long',
      ).join(' ');
      await pumpPlayer(
        tester,
        songs: [buildSong(title: longTitle, artist: longTitle)],
        textScale: 2,
      );

      for (final text in tester.widgetList<Text>(find.text(longTitle))) {
        expect(text.maxLines, 1);
        expect(text.overflow, TextOverflow.ellipsis);
      }
      expect(find.text(longTitle), findsNWidgets(2));
      expect(
        tester.getSize(find.text(longTitle).first).height,
        lessThan(2 * 22 * 2.0),
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('restauration en cours : indicateur de progression', (
    tester,
  ) async {
    useSmallScreen(tester);
    await h.load(tester, buildSongs(2));
    await pumpApp(tester, const PlayerScreen());
    await settleArtwork(tester);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    unawaited(h.service.restoreSession());
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Titre 0'), findsNothing);
  });

  group('contraste', () {
    for (final MapEntry(key: name, value: theme) in themes.entries) {
      testWidgets('thème $name : voile présent, titre à la couleur calculée', (
        tester,
      ) async {
        await pumpPlayer(tester, theme: theme);

        expect(find.byType(ArtworkScrim), findsWidgets);
        final title = tester.widget<Text>(find.text('Titre 0'));
        expect(title.style?.color, artworkTextColor(theme.colorScheme, null));
      });
    }
  });

  group('accessibilité', () {
    for (final MapEntry(key: name, value: theme) in themes.entries) {
      for (final landscape in [false, true]) {
        testWidgets(
          'thème $name${landscape ? ' (paysage)' : ''} : cibles, libellés, contraste',
          (tester) async {
            final handle = tester.ensureSemantics();
            await pumpPlayer(tester, theme: theme, landscape: landscape);

            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
            await expectLater(tester, meetsGuideline(textContrastGuideline));
            handle.dispose();
          },
        );
      }
    }

    testWidgets('avec paroles affichées : cibles, libellés, contraste', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpPlayer(
        tester,
        songs: [_songWithLyrics()],
        theme: AppTheme.dark(),
      );
      await tester.tap(find.text('Paroles'));
      await tester.pump(const Duration(milliseconds: 400));

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    testWidgets('chaque bouton principal a un nom', (tester) async {
      await pumpPlayer(tester);

      for (final tooltip in [
        'Fermer le lecteur',
        'Options de lecture',
        'Lecture aléatoire',
        'Morceau précédent',
        'Lecture',
        'Morceau suivant',
        'Répétition',
        'Favori',
      ]) {
        expect(find.byTooltip(tooltip), findsOneWidget, reason: tooltip);
        final size = tester.getSize(find.byTooltip(tooltip));
        expect(size.width, greaterThanOrEqualTo(48), reason: tooltip);
        expect(size.height, greaterThanOrEqualTo(48), reason: tooltip);
      }
    });
  });

  group('favori', () {
    Future<void> settleFavorites(WidgetTester tester) async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }

    Matcher favoriteButton({required bool toggled}) => matchesSemantics(
      tooltip: 'Favori',
      isButton: true,
      isEnabled: true,
      isFocusable: true,
      hasEnabledState: true,
      hasToggledState: true,
      isToggled: toggled,
      hasTapAction: true,
      hasFocusAction: true,
    );

    for (final landscape in [false, true]) {
      testWidgets(
        '${landscape ? 'paysage' : 'portrait'} : bouton 48 dp à côté du titre',
        (tester) async {
          await pumpPlayer(tester, landscape: landscape);

          final button = tester.getRect(find.byTooltip('Favori'));
          final title = tester.getRect(find.text('Titre 0'));
          expect(button.width, greaterThanOrEqualTo(48));
          expect(button.height, greaterThanOrEqualTo(48));
          expect(title.right, lessThanOrEqualTo(button.left));
          expect(button.center.dy, closeTo(title.center.dy, 30));
        },
      );
    }

    testWidgets('le titre reste centré dans le bloc', (tester) async {
      await pumpPlayer(tester);

      final title = tester.getRect(find.text('Titre 0'));
      final controls = tester.getRect(find.byTooltip('Lecture'));
      expect(title.center.dx, closeTo(controls.center.dx, 1));
    });

    testWidgets('annonce son état de bascule', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpPlayer(tester);
      await settleFavorites(tester);

      expect(
        tester.getSemantics(find.byTooltip('Favori')),
        favoriteButton(toggled: false),
      );

      await tester.runAsync(() => FavoritesService.toggle('/musique/s0.mp3'));
      await tester.pump();

      expect(
        tester.getSemantics(find.byTooltip('Favori')),
        favoriteButton(toggled: true),
      );
      handle.dispose();
    });

    testWidgets('un appui bascule le favori et l\'icône', (tester) async {
      await pumpPlayer(tester, theme: AppTheme.dark());
      await settleFavorites(tester);
      expect(find.byIcon(Icons.favorite_border), findsOneWidget);

      await tester.tap(find.byTooltip('Favori'));
      await settleFavorites(tester);

      expect(FavoritesService.favorites.value, {'/musique/s0.mp3'});
      expect(find.byIcon(Icons.favorite_border), findsNothing);
      expect(find.byIcon(Icons.favorite), findsOneWidget);

      await tester.tap(find.byTooltip('Favori'));
      await settleFavorites(tester);

      expect(FavoritesService.favorites.value, isEmpty);
      expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    });

    testWidgets('actif : icône à la couleur primaire du thème', (tester) async {
      final theme = AppTheme.dark();
      await pumpPlayer(tester, theme: theme);
      await tester.runAsync(() => FavoritesService.toggle('/musique/s0.mp3'));
      await tester.pump();

      final button = tester.widget<IconButton>(
        find.ancestor(
          of: find.byTooltip('Favori'),
          matching: find.byType(IconButton),
        ),
      );
      expect(button.color, theme.colorScheme.primary);
    });

    testWidgets('un favori déjà enregistré est affiché actif', (tester) async {
      SharedPreferences.setMockInitialValues({
        'favorites': ['/musique/s0.mp3'],
      });
      await pumpPlayer(tester);
      await settleFavorites(tester);

      expect(find.byIcon(Icons.favorite), findsOneWidget);
    });
  });

  group('paroles', () {
    testWidgets('sans paroles : pas de bouton « Paroles »', (tester) async {
      await pumpPlayer(tester);

      expect(find.text('Paroles'), findsNothing);
    });

    testWidgets(
      'le bouton « Paroles » remplace la jaquette, sans changer de taille',
      (tester) async {
        await pumpPlayer(tester, songs: [_songWithLyrics()]);
        final side = tester.getSize(bigArtwork());
        expect(find.byType(LyricsView), findsNothing);

        await tester.tap(find.text('Paroles'));
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(LyricsView), findsOneWidget);
        expect(tester.getSize(find.byType(LyricsView)), side);

        await tester.tap(find.text('Paroles'));
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(LyricsView), findsNothing);
        expect(bigArtwork(), findsOneWidget);
      },
    );

    testWidgets('le tap sur la jaquette bascule toujours les paroles', (
      tester,
    ) async {
      await pumpPlayer(tester, songs: [_songWithLyrics()]);

      await tester.tap(bigArtwork());
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(LyricsView), findsOneWidget);
    });

    testWidgets('en paysage, les paroles prennent la place de la jaquette', (
      tester,
    ) async {
      await pumpPlayer(tester, songs: [_songWithLyrics()], landscape: true);
      final artwork = tester.getRect(bigArtwork());

      await tester.tap(find.text('Paroles'));
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.getRect(find.byType(LyricsView)), artwork);
    });

    testWidgets('le bouton annonce son état de bascule', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpPlayer(tester, songs: [_songWithLyrics()]);

      Matcher button({required bool toggled}) => matchesSemantics(
        label: 'Paroles',
        isButton: true,
        isEnabled: true,
        isFocusable: true,
        hasEnabledState: true,
        hasToggledState: true,
        isToggled: toggled,
        hasTapAction: true,
        hasFocusAction: true,
      );

      expect(tester.getSemantics(find.text('Paroles')), button(toggled: false));
      await tester.tap(find.text('Paroles'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.getSemantics(find.text('Paroles')), button(toggled: true));
      handle.dispose();
    });
  });

  group('jaquette', () {
    testWidgets('nommée « Pochette : <titre> » pour les lecteurs d\'écran', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpPlayer(tester);

      expect(find.bySemanticsLabel('Pochette : Titre 0'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('un balayage horizontal change de morceau', (tester) async {
      await pumpPlayer(tester);

      await tester.fling(bigArtwork(), const Offset(-200, 0), 1000);
      await tester.pump();

      verify(() => h.player.seekToNext()).called(1);
    });
  });
}

Song _songWithLyrics() => Song(
  path: '/musique/l.mp3',
  title: 'Avec paroles',
  lyrics: [
    for (var i = 0; i < 30; i++)
      LrcLine(
        timestamp: Duration(seconds: i),
        text: 'Ligne $i',
      ),
  ],
);
