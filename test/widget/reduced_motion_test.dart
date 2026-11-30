import 'dart:async';

import 'package:audio_player/pages/home_page.dart';
import 'package:audio_player/utils/lrc_parser.dart';
import 'package:audio_player/widget/common/artwork_thumbnail.dart';
import 'package:audio_player/widget/player/dominant_color_background.dart';
import 'package:audio_player/widget/player/dominant_color_controller.dart';
import 'package:audio_player/widget/player/lyrics_view.dart';
import 'package:audio_player/widget/pulsing_bars_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../factories/song_factory.dart';
import '../helpers/player_harness.dart';
import '../helpers/widget_harness.dart';

void main() {
  setUpAll(registerAudioFallbacks);

  group('PulsingBarsWidget', () {
    Future<void> pumpBars(WidgetTester tester, {required bool reduce}) =>
        tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduce),
              child: const Scaffold(body: PulsingBarsWidget(size: 28)),
            ),
          ),
        );

    List<double> heights(WidgetTester tester) => tester
        .widgetList<Container>(
          find.descendant(
            of: find.byType(PulsingBarsWidget),
            matching: find.byType(Container),
          ),
        )
        .map((c) => c.constraints!.maxHeight)
        .toList();

    testWidgets('animations désactivées : barres figées et variées', (
      tester,
    ) async {
      await pumpBars(tester, reduce: true);
      final before = heights(tester);

      await tester.pump(const Duration(milliseconds: 300));

      expect(heights(tester), before);
      expect(tester.hasRunningAnimations, isFalse);
      expect(before.toSet().length, greaterThan(1));
    });

    testWidgets('animations actives : les hauteurs varient', (tester) async {
      await pumpBars(tester, reduce: false);
      final before = heights(tester);

      await tester.pump(const Duration(milliseconds: 300));

      expect(heights(tester), isNot(before));
      expect(tester.hasRunningAnimations, isTrue);
    });

    testWidgets('réagit au changement de MediaQuery en cours de route', (
      tester,
    ) async {
      await pumpBars(tester, reduce: false);
      expect(tester.hasRunningAnimations, isTrue);

      await pumpBars(tester, reduce: true);
      final frozen = heights(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(heights(tester), frozen);
      expect(tester.hasRunningAnimations, isFalse);

      await pumpBars(tester, reduce: false);
      await tester.pump(const Duration(milliseconds: 300));
      expect(heights(tester), isNot(frozen));
      expect(tester.hasRunningAnimations, isTrue);
    });
  });

  group('DominantColorBackground', () {
    Future<Duration> transitionDuration(
      WidgetTester tester, {
      required bool reduce,
    }) async {
      final controller = DominantColorController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: DominantColorBackground(
              controller: controller,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      return tester
          .widget<TweenAnimationBuilder<Color?>>(
            find.byType(TweenAnimationBuilder<Color?>),
          )
          .duration;
    }

    testWidgets('durée nulle si les animations sont désactivées', (
      tester,
    ) async {
      expect(await transitionDuration(tester, reduce: true), Duration.zero);
    });

    testWidgets('700 ms sinon', (tester) async {
      expect(
        await transitionDuration(tester, reduce: false),
        const Duration(milliseconds: 700),
      );
    });
  });

  group('LyricsView', () {
    final lyrics = [
      for (var i = 0; i < 30; i++)
        LrcLine(
          timestamp: Duration(seconds: i),
          text: 'Ligne $i',
        ),
    ];
    late StreamController<Duration> position;

    setUp(() => position = StreamController<Duration>());
    tearDown(() => position.close());

    Future<double> offsetAfterFirstFrame(
      WidgetTester tester, {
      required bool reduce,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: Scaffold(
              body: LyricsView(lyrics: lyrics, positionStream: position.stream),
            ),
          ),
        ),
      );
      position.add(const Duration(seconds: 20));
      await tester.pump();
      await tester.pump();
      return tester.widget<ListView>(find.byType(ListView)).controller!.offset;
    }

    testWidgets('animations désactivées : saut immédiat à la ligne', (
      tester,
    ) async {
      final offset = await offsetAfterFirstFrame(tester, reduce: true);

      expect(offset, 20 * 40.0 - (200 - 40) / 2);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('animations actives : défilement animé', (tester) async {
      final offset = await offsetAfterFirstFrame(tester, reduce: false);

      expect(offset, lessThan(20 * 40.0 - (200 - 40) / 2));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
    });
  });

  group('HomePage', () {
    late WidgetHarness h;

    setUp(() => h = WidgetHarness(playing: true));
    tearDown(() => h.dispose());

    final artworkRotation = find.ancestor(
      of: find.byType(ArtworkThumbnail),
      matching: find.byType(RotationTransition),
    );

    Future<RotationTransition> pumpHome(
      WidgetTester tester, {
      required bool reduce,
    }) async {
      await h.load(tester, buildSongs(2));
      useSmallScreen(tester);
      await pumpApp(tester, const HomePage(), disableAnimations: reduce);
      await settleArtwork(tester);
      await tester.pump(const Duration(seconds: 2));
      return tester.widget<RotationTransition>(artworkRotation);
    }

    testWidgets('lecture + animations actives : la jaquette tourne', (
      tester,
    ) async {
      final rotation = await pumpHome(tester, reduce: false);

      expect(rotation.turns.value, greaterThan(0));
    });

    testWidgets('animations désactivées : la jaquette ne tourne pas', (
      tester,
    ) async {
      final rotation = await pumpHome(tester, reduce: true);

      expect(rotation.turns.value, 0);
      expect(
        tester.widget<AnimatedSwitcher>(find.byType(AnimatedSwitcher)).duration,
        Duration.zero,
      );
    });

    testWidgets('la rotation suit le changement de réglage', (tester) async {
      await pumpHome(tester, reduce: true);
      expect(tester.hasRunningAnimations, isFalse);

      await pumpApp(tester, const HomePage());
      await tester.pump(const Duration(seconds: 1));

      final rotation = tester.widget<RotationTransition>(artworkRotation);
      expect(rotation.turns.value, greaterThan(0));
    });

    testWidgets('désactivation en cours de lecture : jaquette remise droite', (
      tester,
    ) async {
      final rotation = await pumpHome(tester, reduce: false);
      expect(rotation.turns.value, greaterThan(0));

      await pumpApp(tester, const HomePage(), disableAnimations: true);
      await tester.pump(const Duration(seconds: 1));

      expect(rotation.turns.value, 0);
      expect((rotation.turns as AnimationController).isAnimating, isFalse);
    });
  });
}
