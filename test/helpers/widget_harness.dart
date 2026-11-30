import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/artwork_cache.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'player_harness.dart';

/// [PlayerHarness] dont le service remplace le singleton `PlayerService()` et
/// dont les flux lus par les widgets sont stubbés. À libérer dans `tearDown`.
class WidgetHarness extends PlayerHarness {
  WidgetHarness({
    Duration? duration,
    Duration position = Duration.zero,
    bool playing = false,
  }) {
    SharedPreferences.setMockInitialValues({});
    PlayerService.debugOverride = service;
    ArtworkBytesCache.debugOverride = ArtworkBytesCache(
      reader: (_) async => null,
    );
    when(() => player.duration).thenReturn(duration);
    when(() => player.durationStream).thenAnswer((_) => Stream.value(duration));
    when(() => player.position).thenReturn(position);
    when(() => player.positionStream).thenAnswer((_) => Stream.value(position));
    when(() => player.playing).thenReturn(playing);
    when(() => player.playingStream).thenAnswer((_) => Stream.value(playing));
    when(() => player.playerStateStream).thenAnswer(
      (_) => Stream.value(PlayerState(playing, ProcessingState.ready)),
    );
    when(() => player.speedStream).thenAnswer((_) => Stream.value(1.0));
    when(
      () => player.shuffleModeEnabledStream,
    ).thenAnswer((_) => Stream.value(false));
    when(
      () => player.loopModeStream,
    ).thenAnswer((_) => Stream.value(LoopMode.off));
  }

  /// Charge [songs] dans la file, comme le ferait l'application.
  Future<void> load(
    WidgetTester tester,
    List<Song> songs, {
    int index = 0,
  }) async {
    await tester.runAsync(() => service.loadQueue(songs, initialIndex: index));
  }

  @override
  Future<void> dispose() {
    PlayerService.debugOverride = null;
    ArtworkBytesCache.debugOverride = null;
    return super.dispose();
  }
}

/// Écran 360x640 (640x360 en [landscape]) à densité 1, remis à zéro en fin de
/// test.
void useSmallScreen(WidgetTester tester, {bool landscape = false}) {
  tester.view.physicalSize = landscape
      ? const Size(640, 360)
      : const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> pumpApp(
  WidgetTester tester,
  Widget home, {
  ThemeData? theme,
  double textScale = 1,
  bool disableAnimations = false,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: disableAnimations,
        ),
        child: child!,
      ),
      home: home,
    ),
  );
}

/// Laisse se terminer les lectures de pochette (cache factice : quelques
/// microtâches) pour qu'aucun minuteur ne reste en attente.
Future<void> settleArtwork(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}
