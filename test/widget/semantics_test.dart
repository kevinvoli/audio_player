import 'package:audio_player/pages/home_page.dart';
import 'package:audio_player/widget/common/artwork_thumbnail.dart';
import 'package:audio_player/widget/library/song_row_trailing.dart';
import 'package:audio_player/widget/mini_player_widget.dart';
import 'package:audio_player/widget/progress_bar_widget.dart';
import 'package:audio_player/widget/shuffle_repeat_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';

import '../factories/song_factory.dart';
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

  SemanticsData dataOf(WidgetTester tester, Finder finder) =>
      tester.getSemantics(finder).getSemanticsData();

  group('mini-player', () {
    late int taps;

    setUp(() => taps = 0);

    Future<void> pumpMini(WidgetTester tester, {String? title}) async {
      await h.load(tester, [buildSong(title: title ?? 'Titre 0')]);
      await pumpApp(
        tester,
        Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: MiniPlayerWidget(onTap: () => taps++),
          ),
        ),
      );
      await settleArtwork(tester);
    }

    testWidgets('un seul nœud bouton « Ouvrir le lecteur : <titre> »', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpMini(tester);

      final node = tester.getSemantics(
        find.bySemanticsLabel('Ouvrir le lecteur : Titre 0'),
      );
      expect(
        node,
        matchesSemantics(
          label: 'Ouvrir le lecteur : Titre 0',
          isButton: true,
          hasTapAction: true,
          hasFocusAction: true,
          isFocusable: true,
        ),
      );
      handle.dispose();
    });

    testWidgets('titre blanc : libellé issu du nom de fichier', (tester) async {
      final handle = tester.ensureSemantics();
      await h.load(tester, [buildSong(title: '')]);
      await pumpApp(
        tester,
        Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: MiniPlayerWidget(onTap: () {}),
          ),
        ),
      );

      expect(find.bySemanticsLabel('Ouvrir le lecteur : a'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('titre et artiste ne sont pas annoncés en double', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpMini(tester);

      expect(find.bySemanticsLabel('Titre 0'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Artiste inconnu')), findsNothing);
      expect(find.text('Titre 0'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'^\d+%$')),
        findsNothing,
        reason: 'barre de progression décorative',
      );
      handle.dispose();
    });

    testWidgets('les trois boutons restent des nœuds séparés', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpMini(tester);

      final miniPlayer = tester.getSemantics(
        find.bySemanticsLabel('Ouvrir le lecteur : Titre 0'),
      );
      final ids = {miniPlayer.id};
      for (final tooltip in [
        'Morceau précédent',
        'Lecture',
        'Morceau suivant',
      ]) {
        final node = tester.getSemantics(find.byTooltip(tooltip));
        expect(
          node.getSemanticsData().hasAction(SemanticsAction.tap),
          isTrue,
          reason: tooltip,
        );
        ids.add(node.id);
      }
      expect(ids, hasLength(4));
      handle.dispose();
    });

    testWidgets('appui visuel : onTap appelé', (tester) async {
      await pumpMini(tester);

      await tester.tap(find.text('Titre 0'));

      expect(taps, 1);
    });

    testWidgets("action sémantique de toucher : onTap appelé", (tester) async {
      final handle = tester.ensureSemantics();
      await pumpMini(tester);

      tester.semantics.tap(
        find.semantics.byLabel('Ouvrir le lecteur : Titre 0'),
      );

      expect(taps, 1);
      handle.dispose();
    });

    testWidgets('appui sur un bouton de contrôle : pas de onTap', (
      tester,
    ) async {
      await pumpMini(tester);

      await tester.tap(find.byTooltip('Morceau suivant'));

      expect(taps, 0);
      verify(() => h.player.seekToNext()).called(1);
    });
  });

  group('barre de position', () {
    testWidgets('le curseur annonce « 1:23 sur 3:45 »', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, Scaffold(body: ProgressBar()));
      await tester.pump();

      expect(dataOf(tester, find.byType(Slider)).value, '1:23 sur 3:45');
      handle.dispose();
    });

    testWidgets('« 1:02:05 sur 2:30:00 » au-delà d\'une heure', (tester) async {
      final handle = tester.ensureSemantics();
      when(
        () => h.player.duration,
      ).thenReturn(const Duration(hours: 2, minutes: 30));
      when(() => h.player.positionStream).thenAnswer(
        (_) => Stream.value(const Duration(hours: 1, minutes: 2, seconds: 5)),
      );
      await pumpApp(tester, Scaffold(body: ProgressBar()));
      await tester.pump();

      expect(dataOf(tester, find.byType(Slider)).value, '1:02:05 sur 2:30:00');
      handle.dispose();
    });

    testWidgets('boutons de boucle : trois cibles nommées', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, Scaffold(body: ProgressBar()));
      await tester.pump();

      for (final tooltip in ['Point A', 'Point B', 'Effacer la boucle']) {
        expect(
          tester.getSemantics(find.byTooltip(tooltip)),
          matchesSemantics(
            isButton: true,
            isEnabled: true,
            isFocusable: true,
            hasEnabledState: true,
            hasTapAction: true,
            hasFocusAction: true,
            tooltip: tooltip,
          ),
        );
      }
      handle.dispose();
    });

    testWidgets('marqueurs « A » et « B » exclus de la sémantique', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester, Scaffold(body: ProgressBar()));
      await tester.pump();
      final loop = h.service.abLoop;
      loop.setStart(const Duration(seconds: 10));
      loop.setEnd(const Duration(seconds: 20));
      await tester.pump();

      expect(find.text('A'), findsOneWidget);
      expect(find.text('B'), findsOneWidget);
      expect(find.bySemanticsLabel('A'), findsNothing);
      expect(find.bySemanticsLabel('B'), findsNothing);
      handle.dispose();
    });
  });

  group('aléatoire et répétition', () {
    testWidgets('aléatoire : état de bascule dans la sémantique', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      for (final enabled in [false, true]) {
        when(
          () => h.player.shuffleModeEnabledStream,
        ).thenAnswer((_) => Stream.value(enabled));
        await pumpApp(
          tester,
          Scaffold(body: ShuffleRepeatWidget(key: ValueKey(enabled))),
        );
        await tester.pump();

        expect(
          tester.getSemantics(find.byTooltip('Lecture aléatoire')),
          matchesSemantics(
            isButton: true,
            isEnabled: true,
            isFocusable: true,
            hasEnabledState: true,
            hasToggledState: true,
            isToggled: enabled,
            hasTapAction: true,
            hasFocusAction: true,
            tooltip: 'Lecture aléatoire',
          ),
        );
      }
      handle.dispose();
    });

    testWidgets('répétition : valeur désactivée, tout, morceau', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      const states = {
        LoopMode.off: 'désactivée',
        LoopMode.all: 'tout',
        LoopMode.one: 'morceau',
      };
      for (final MapEntry(key: mode, value: state) in states.entries) {
        when(
          () => h.player.loopModeStream,
        ).thenAnswer((_) => Stream.value(mode));
        await pumpApp(
          tester,
          Scaffold(body: ShuffleRepeatWidget(key: ValueKey(mode))),
        );
        await tester.pump();

        expect(dataOf(tester, find.byTooltip('Répétition')).value, state);
      }
      handle.dispose();
    });

    testWidgets('les boutons déclenchent le service', (tester) async {
      await pumpApp(tester, const Scaffold(body: ShuffleRepeatWidget()));
      await tester.pump();

      await tester.tap(find.byTooltip('Lecture aléatoire'));
      await tester.tap(find.byTooltip('Répétition'));

      verify(() => h.player.setShuffleModeEnabled(true)).called(1);
      verify(() => h.player.setLoopMode(LoopMode.all)).called(1);
    });
  });

  group('favori', () {
    for (final favorite in [false, true]) {
      testWidgets('isFavorite: $favorite : état de bascule annoncé', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        final taps = <bool>[];
        await pumpApp(
          tester,
          Scaffold(
            body: SongRowTrailing(
              isFavorite: favorite,
              onToggleFavorite: () => taps.add(favorite),
              isCurrent: false,
              isPlaying: false,
            ),
          ),
        );

        expect(
          tester.getSemantics(find.byTooltip('Favori')),
          matchesSemantics(
            isButton: true,
            isEnabled: true,
            isFocusable: true,
            hasEnabledState: true,
            hasToggledState: true,
            isToggled: favorite,
            hasTapAction: true,
            hasFocusAction: true,
            tooltip: 'Favori',
          ),
        );
        expect(tester.getSize(find.byTooltip('Favori')), const Size(48, 48));
        await tester.tap(find.byTooltip('Favori'));
        expect(taps, [favorite]);
        handle.dispose();
      });
    }

    testWidgets("l'icône de lecture à droite est décorative", (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(
        tester,
        Scaffold(
          body: SongRowTrailing(
            isFavorite: false,
            onToggleFavorite: () {},
            isCurrent: true,
            isPlaying: false,
          ),
        ),
      );

      expect(
        find.ancestor(
          of: find.byIcon(Icons.play_circle),
          matching: find.byType(ExcludeSemantics),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  testWidgets('Home : la grande jaquette est nommée « Pochette : <titre> »', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await h.load(tester, buildSongs(2));
    useSmallScreen(tester);
    await pumpApp(tester, const HomePage());
    await settleArtwork(tester);

    expect(
      tester.getSemantics(find.bySemanticsLabel('Pochette : Titre 0')),
      matchesSemantics(
        label: 'Pochette : Titre 0',
        isImage: true,
        hasScrollLeftAction: true,
        hasScrollRightAction: true,
      ),
    );
    handle.dispose();
  });

  group('ArtworkThumbnail', () {
    Future<List<String>> labelsOf(
      WidgetTester tester,
      ArtworkThumbnail thumbnail,
    ) async {
      await pumpApp(tester, Scaffold(body: Center(child: thumbnail)));
      await settleArtwork(tester);
      return tester.semantics
          .simulatedAccessibilityTraversal()
          .map((node) => node.label)
          .toList();
    }

    testWidgets('sans libellé : exclue de la sémantique, placeholder compris', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();

      final labels = await labelsOf(
        tester,
        ArtworkThumbnail(song: buildSong(title: 'X')),
      );

      expect(labels, isEmpty);
      handle.dispose();
    });

    testWidgets('avec libellé : image nommée', (tester) async {
      final handle = tester.ensureSemantics();

      final labels = await labelsOf(
        tester,
        ArtworkThumbnail(
          song: buildSong(title: 'X'),
          semanticLabel: 'Pochette : X',
        ),
      );

      expect(labels, ['Pochette : X']);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Pochette : X')),
        matchesSemantics(label: 'Pochette : X', isImage: true),
      );
      handle.dispose();
    });
  });
}
