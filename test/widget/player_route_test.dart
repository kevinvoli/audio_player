import 'package:audio_player/pages/player_screen.dart';
import 'package:audio_player/services/artwork_cache.dart';
import 'package:audio_player/widget/common/artwork_thumbnail.dart';
import 'package:audio_player/widget/mini_player_widget.dart';
import 'package:audio_player/widget/player_route.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../factories/song_factory.dart';
import '../helpers/player_harness.dart';
import '../helpers/widget_harness.dart';

void main() {
  late WidgetHarness h;

  setUpAll(registerAudioFallbacks);

  setUp(() => h = WidgetHarness());

  tearDown(() => h.dispose());

  Future<void> pumpOpener(
    WidgetTester tester, {
    bool disableAnimations = false,
  }) async {
    useSmallScreen(tester);
    await h.load(tester, buildSongs(2));
    await pumpApp(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () =>
                  Navigator.of(context).push(PlayerRoute.of(context)),
              child: const Text('Ouvrir'),
            ),
          ),
        ),
      ),
      disableAnimations: disableAnimations,
    );
  }

  double playerTop(WidgetTester tester) =>
      tester.getTopLeft(find.byType(PlayerScreen)).dy;

  test('300 ms par défaut, aucune durée sans animation', () {
    final animated = PlayerRoute();
    final instant = PlayerRoute(animated: false);

    expect(animated.transitionDuration, const Duration(milliseconds: 300));
    expect(animated.reverseTransitionDuration, PlayerRoute.slideDuration);
    expect(instant.transitionDuration, Duration.zero);
    expect(instant.reverseTransitionDuration, Duration.zero);
  });

  testWidgets('glisse de bas en haut en 300 ms', (tester) async {
    await pumpOpener(tester);

    await tester.tap(find.text('Ouvrir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(playerTop(tester), closeTo(640, 5));

    await tester.pump(const Duration(milliseconds: 150));
    expect(playerTop(tester), inExclusiveRange(0, 640));

    await tester.pump(const Duration(milliseconds: 160));
    expect(playerTop(tester), 0);
  });

  testWidgets('la courbe est easeOutCubic : plus de la moitié à mi-parcours', (
    tester,
  ) async {
    await pumpOpener(tester);

    await tester.tap(find.text('Ouvrir'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    final expected = 640 * (1 - Curves.easeOutCubic.transform(0.5));
    expect(playerTop(tester), closeTo(expected, 15));
  });

  testWidgets('disableAnimations : route complète après un seul pump', (
    tester,
  ) async {
    await pumpOpener(tester, disableAnimations: true);

    await tester.tap(find.text('Ouvrir'));
    await tester.pump();

    expect(find.byType(PlayerScreen), findsOneWidget);
    expect(playerTop(tester), 0);
    final route = ModalRoute.of(tester.element(find.byType(PlayerScreen)))!;
    expect(route.animation!.status, AnimationStatus.completed);
    expect(route.animation!.value, 1);
  });

  testWidgets('disableAnimations : la fermeture est immédiate aussi', (
    tester,
  ) async {
    await pumpOpener(tester, disableAnimations: true);
    await tester.tap(find.text('Ouvrir'));
    await tester.pump();

    await tester.tap(find.byTooltip('Fermer le lecteur'));
    await tester.pump();
    await tester.pump();

    expect(find.byType(PlayerScreen), findsNothing);
  });

  group('vol Hero de la jaquette', () {
    Future<void> pumpMini(WidgetTester tester) async {
      useSmallScreen(tester);
      await h.load(tester, buildSongs(2));
      await pumpApp(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: MiniPlayerWidget(
                onTap: () =>
                    Navigator.of(context).push(PlayerRoute.of(context)),
              ),
            ),
          ),
        ),
      );
      await settleArtwork(tester);
    }

    testWidgets('la jaquette du mini-player vole vers celle du lecteur', (
      tester,
    ) async {
      await pumpMini(tester);
      final mini = tester.getRect(find.byType(ArtworkThumbnail));

      await tester.tap(find.byType(MiniPlayerWidget));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final flying = tester.getRect(find.byType(ArtworkThumbnail).last);
      expect(flying.width, greaterThan(mini.width));

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      final landed = tester.getRect(find.byType(ArtworkThumbnail).last);
      expect(landed.width, greaterThan(flying.width));
      expect(landed.width, closeTo(landed.height, 0.01));
      expect(tester.takeException(), isNull);
    });

    testWidgets('le vol utilise la jaquette du cache, pas le placeholder', (
      tester,
    ) async {
      final cache = ArtworkBytesCache(reader: (_) async => _pixel);
      ArtworkBytesCache.debugOverride = cache;
      await tester.runAsync(() => cache.bytesFor('/musique/s0.mp3'));
      await pumpMini(tester);
      expect(find.byIcon(Icons.music_note), findsNothing);

      await tester.tap(find.byType(MiniPlayerWidget));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final shuttle = find.byType(ArtworkThumbnail).last;
      expect(tester.widget<ArtworkThumbnail>(shuttle).size, 44);
      expect(
        find.descendant(of: shuttle, matching: find.byType(Image)),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.music_note), findsNothing);
      // Laisse expirer le délai d'extraction de la couleur dominante.
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('au retour, la jaquette revient vers le mini-player', (
      tester,
    ) async {
      await pumpMini(tester);
      await tester.tap(find.byType(MiniPlayerWidget));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      final big = tester.getRect(find.byType(ArtworkThumbnail).last);

      await tester.tap(find.byTooltip('Fermer le lecteur'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final flying = tester.getRect(find.byType(ArtworkThumbnail).last);
      expect(flying.width, lessThan(big.width));

      await tester.pump(const Duration(milliseconds: 800));
      expect(find.byType(PlayerScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}

final Uint8List _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);
