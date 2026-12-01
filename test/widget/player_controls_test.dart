import 'dart:async';

import 'package:audio_player/widget/player_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/player_harness.dart';
import '../helpers/widget_harness.dart';

void main() {
  late WidgetHarness h;
  late StreamController<PlayerState> states;

  setUpAll(registerAudioFallbacks);

  setUp(() {
    h = WidgetHarness();
    states = StreamController<PlayerState>.broadcast();
    when(() => h.player.playerStateStream).thenAnswer((_) => states.stream);
  });

  tearDown(() async {
    await states.close();
    await h.dispose();
  });

  Future<void> pumpControls(
    WidgetTester tester, {
    PlayerControlsSize size = PlayerControlsSize.regular,
    Widget? leading,
    Widget? trailing,
  }) async {
    await pumpApp(
      tester,
      Scaffold(
        body: PlayerControls(size: size, leading: leading, trailing: trailing),
      ),
    );
  }

  Future<void> emit(
    WidgetTester tester,
    ProcessingState processing, {
    bool playing = false,
  }) async {
    when(() => h.player.playing).thenReturn(playing);
    when(() => h.player.processingState).thenReturn(processing);
    states.add(PlayerState(playing, processing));
    await tester.pump();
    await tester.pump();
  }

  IconButton buttonWith(WidgetTester tester, IconData icon) =>
      tester.widget<IconButton>(
        find.ancestor(of: find.byIcon(icon), matching: find.byType(IconButton)),
      );

  double iconSize(WidgetTester tester, IconData icon) =>
      buttonWith(tester, icon).iconSize!;

  group('icône de lecture', () {
    testWidgets('avant tout état : lecture proposée', (tester) async {
      await pumpControls(tester);

      expect(find.byIcon(Icons.play_circle), findsOneWidget);
      expect(find.byTooltip('Lecture'), findsOneWidget);
    });

    testWidgets('prêt à l\'arrêt : lecture', (tester) async {
      await pumpControls(tester);
      await emit(tester, ProcessingState.ready);

      expect(find.byIcon(Icons.play_circle), findsOneWidget);
      expect(find.byIcon(Icons.pause_circle), findsNothing);
    });

    testWidgets('en lecture : pause', (tester) async {
      await pumpControls(tester);
      await emit(tester, ProcessingState.ready, playing: true);

      expect(find.byIcon(Icons.pause_circle), findsOneWidget);
      expect(find.byTooltip('Pause'), findsOneWidget);
      expect(find.byIcon(Icons.play_circle), findsNothing);
    });

    testWidgets('fin de file : rejouer, même si playing reste vrai', (
      tester,
    ) async {
      await pumpControls(tester);
      await emit(tester, ProcessingState.completed, playing: true);

      expect(find.byIcon(Icons.replay), findsOneWidget);
      expect(find.byTooltip('Rejouer'), findsOneWidget);
      expect(find.byIcon(Icons.pause_circle), findsNothing);
      expect(find.byIcon(Icons.play_circle), findsNothing);
    });

    testWidgets('l\'icône suit les transitions d\'état', (tester) async {
      await pumpControls(tester);

      await emit(tester, ProcessingState.ready, playing: true);
      expect(find.byIcon(Icons.pause_circle), findsOneWidget);
      await emit(tester, ProcessingState.ready);
      expect(find.byIcon(Icons.play_circle), findsOneWidget);
      await emit(tester, ProcessingState.completed);
      expect(find.byIcon(Icons.replay), findsOneWidget);
    });
  });

  group('chargement', () {
    for (final processing in [
      ProcessingState.loading,
      ProcessingState.buffering,
    ]) {
      testWidgets('${processing.name} : le bouton central est désactivé', (
        tester,
      ) async {
        await pumpControls(tester);
        await emit(tester, processing);

        expect(buttonWith(tester, Icons.play_circle).onPressed, isNull);
        await tester.tap(find.byIcon(Icons.play_circle));
        verifyNever(() => h.player.play());
      });
    }

    testWidgets('prêt : le bouton central est actif', (tester) async {
      await pumpControls(tester);
      await emit(tester, ProcessingState.loading);
      await emit(tester, ProcessingState.ready);

      expect(buttonWith(tester, Icons.play_circle).onPressed, isNotNull);
    });
  });

  group('actions', () {
    testWidgets('lecture : lance la lecture', (tester) async {
      await pumpControls(tester);
      await emit(tester, ProcessingState.ready);

      await tester.tap(find.byIcon(Icons.play_circle));
      await tester.pump();

      verify(() => h.player.play()).called(1);
      verifyNever(() => h.player.pause());
    });

    testWidgets('pause : met en pause', (tester) async {
      await pumpControls(tester);
      await emit(tester, ProcessingState.ready, playing: true);

      await tester.tap(find.byIcon(Icons.pause_circle));
      await tester.pump();

      verify(() => h.player.pause()).called(1);
      verifyNever(() => h.player.play());
    });

    testWidgets('rejouer : revient au début puis relance', (tester) async {
      await pumpControls(tester);
      await emit(tester, ProcessingState.completed, playing: true);

      await tester.tap(find.byIcon(Icons.replay));
      await tester.pump();

      verify(() => h.player.seek(Duration.zero, index: 0)).called(1);
      verify(() => h.player.play()).called(1);
    });

    testWidgets('suivant et précédent pilotent le lecteur', (tester) async {
      await pumpControls(tester);
      await emit(tester, ProcessingState.ready);

      await tester.tap(find.byIcon(Icons.skip_next));
      await tester.pump();
      verify(() => h.player.seekToNext()).called(1);

      await tester.tap(find.byIcon(Icons.skip_previous));
      await tester.pump();
      verify(() => h.player.seekToPrevious()).called(1);
    });

    testWidgets('dernier morceau : suivant est désactivé', (tester) async {
      when(() => h.player.hasNext).thenReturn(false);
      await pumpControls(tester);
      await emit(tester, ProcessingState.ready);

      expect(buttonWith(tester, Icons.skip_next).onPressed, isNull);
      expect(buttonWith(tester, Icons.skip_previous).onPressed, isNotNull);
    });
  });

  group('tailles', () {
    Future<void> expectSizes(
      WidgetTester tester,
      PlayerControlsSize size, {
      required double play,
      required double skip,
    }) async {
      await pumpControls(tester, size: size);
      await emit(tester, ProcessingState.ready);

      expect(iconSize(tester, Icons.play_circle), play);
      expect(iconSize(tester, Icons.skip_next), skip);
      expect(iconSize(tester, Icons.skip_previous), skip);
    }

    testWidgets('regular', (tester) async {
      await expectSizes(tester, PlayerControlsSize.regular, play: 60, skip: 40);
    });

    testWidgets('compact', (tester) async {
      await expectSizes(tester, PlayerControlsSize.compact, play: 36, skip: 28);
    });

    testWidgets('large', (tester) async {
      await expectSizes(tester, PlayerControlsSize.large, play: 72, skip: 40);
    });

    testWidgets('compact : bouton central en couleur primaire', (tester) async {
      await pumpControls(tester, size: PlayerControlsSize.compact);
      await emit(tester, ProcessingState.ready);

      final primary = Theme.of(
        tester.element(find.byType(PlayerControls)),
      ).colorScheme.primary;
      expect(buttonWith(tester, Icons.play_circle).color, primary);
      expect(buttonWith(tester, Icons.skip_next).color, isNull);
    });

    testWidgets('large : la rangée rétrécit plutôt que de déborder', (
      tester,
    ) async {
      useSmallScreen(tester);
      tester.view.physicalSize = const Size(240, 640);
      await pumpControls(
        tester,
        size: PlayerControlsSize.large,
        leading: const SizedBox(width: 48, height: 48),
        trailing: const SizedBox(width: 48, height: 48),
      );
      await emit(tester, ProcessingState.ready);

      expect(tester.takeException(), isNull);
      expect(find.byType(FittedBox), findsOneWidget);
    });
  });

  testWidgets('leading et trailing encadrent les trois boutons', (
    tester,
  ) async {
    await pumpControls(
      tester,
      leading: const Icon(Icons.shuffle),
      trailing: const Icon(Icons.repeat),
    );
    await emit(tester, ProcessingState.ready);

    final xs = [
      Icons.shuffle,
      Icons.skip_previous,
      Icons.play_circle,
      Icons.skip_next,
      Icons.repeat,
    ].map((icon) => tester.getCenter(find.byIcon(icon)).dx).toList();
    expect(xs, orderedEquals([...xs]..sort()));
    expect(xs.toSet(), hasLength(5));
  });
}
