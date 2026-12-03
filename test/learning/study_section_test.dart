import 'package:audio_player/learning/learning_services.dart';
import 'package:audio_player/learning/learning_settings.dart';
import 'package:audio_player/learning/pages/study_page.dart';
import 'package:audio_player/learning/widgets/study_section.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/equalizer_service.dart';
import 'package:audio_player/utils/lrc_parser.dart';
import 'package:audio_player/widget/playback_options_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/player_harness.dart';
import '../helpers/widget_harness.dart';
import 'fake_learning_player_bridge.dart';

const _open = 'Étudier phrase par phrase';

Song songWith(List<LrcLine>? lyrics) =>
    Song(path: 'a.mp3', title: 'Titre', durationMs: 12000, lyrics: lyrics);

final _lyrics = [
  const LrcLine(timestamp: Duration.zero, text: 'Hello'),
  const LrcLine(timestamp: Duration(seconds: 4), text: 'World'),
];

final _openButton = find.ancestor(
  of: find.text(_open),
  matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
);

void main() {
  late WidgetHarness h;
  late FakeLearningPlayerBridge bridge;
  final equalizer = EqualizerService.forTesting(isAndroid: false);

  setUpAll(registerAudioFallbacks);

  void useSong(Song song) {
    bridge = FakeLearningPlayerBridge(song: song);
    LearningServices.debugOverride = LearningServices.withDefaults(
      playerBridge: bridge,
    );
  }

  setUp(() {
    h = WidgetHarness();
    learningEnabled.value = false;
    useSong(songWith(_lyrics));
  });

  tearDown(() async {
    learningEnabled.value = false;
    LearningServices.debugOverride = null;
    await bridge.close();
    await h.dispose();
  });

  Future<void> pumpSheet(WidgetTester tester) async {
    useSmallScreen(tester);
    await pumpApp(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: PlaybackOptionsSheet(equalizer: equalizer),
        ),
      ),
    );
  }

  group('visibilité', () {
    testWidgets('mode désactivé : feuille inchangée', (tester) async {
      await pumpSheet(tester);

      expect(find.byType(StudySection), findsOneWidget);
      expect(find.text(_open), findsNothing);
      expect(find.text('Apprentissage'), findsNothing);
      for (final title in [
        'Vitesse de lecture',
        'Minuterie de mise en veille',
        'Boucle A-B',
      ]) {
        expect(find.text(title), findsOneWidget, reason: title);
      }
    });

    testWidgets('mode activé sans paroles : absente', (tester) async {
      useSong(songWith(null));
      learningEnabled.value = true;
      await pumpSheet(tester);

      expect(find.text(_open), findsNothing);
    });

    testWidgets('mode activé, paroles vides : absente', (tester) async {
      useSong(songWith([const LrcLine(timestamp: Duration.zero, text: ' ')]));
      learningEnabled.value = true;
      await pumpSheet(tester);

      expect(find.text(_open), findsNothing);
    });

    testWidgets('mode activé avec paroles : présente', (tester) async {
      learningEnabled.value = true;
      await pumpSheet(tester);

      expect(find.text('Apprentissage'), findsOneWidget);
      expect(find.text(_open), findsOneWidget);
      await tester.ensureVisible(_openButton);
      await tester.pump();
      expect(tester.getSize(_openButton).height, greaterThanOrEqualTo(48));
    });

    testWidgets('suit le réglage du mode apprentissage', (tester) async {
      await pumpSheet(tester);
      expect(find.text(_open), findsNothing);

      learningEnabled.value = true;
      await tester.pump();
      expect(find.text(_open), findsOneWidget);

      learningEnabled.value = false;
      await tester.pump();
      expect(find.text(_open), findsNothing);
    });

    testWidgets('suit le changement de morceau', (tester) async {
      learningEnabled.value = true;
      await pumpSheet(tester);
      expect(find.text(_open), findsOneWidget);

      bridge.emitSong(songWith(null));
      await tester.pump();
      expect(find.text(_open), findsNothing);

      bridge.emitSong(songWith(_lyrics));
      await tester.pump();
      expect(find.text(_open), findsOneWidget);
    });
  });

  testWidgets('le bouton ferme la feuille et ouvre l\'écran Étude', (
    tester,
  ) async {
    useSmallScreen(tester);
    learningEnabled.value = true;
    await pumpApp(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () =>
                showPlaybackOptionsSheet(context, equalizer: equalizer),
            child: const Text('Options'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Options'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(_openButton);
    await tester.pump();
    await tester.tap(_openButton);
    await tester.pump();
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();

    expect(find.byType(StudyPage), findsOneWidget);
    expect(find.byType(PlaybackOptionsSheet), findsNothing);
    expect(find.text('Hello'), findsOneWidget);
    expect(find.text('World'), findsOneWidget);
    expect(find.text('Titre'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(StudyPage), findsNothing);
    expect(find.text('Options'), findsOneWidget);
  });
}
