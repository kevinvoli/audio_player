import 'package:audio_player/pages/play_list_page.dart';
import 'package:audio_player/pages/player_screen.dart';
import 'package:audio_player/theme/app_theme.dart';
import 'package:audio_player/widget/mini_player_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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

  Future<void> expectGuidelines(WidgetTester tester) async {
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  }

  final themes = {'clair': AppTheme.light(), 'sombre': AppTheme.dark()};

  for (final MapEntry(key: name, value: theme) in themes.entries) {
    group('thème $name', () {
      testWidgets('PlayerScreen avec lecteur chargé', (tester) async {
        final handle = tester.ensureSemantics();

        await h.load(tester, buildSongs(3));

        await pumpApp(tester, const PlayerScreen(), theme: theme);
        await settleArtwork(tester);

        await expectGuidelines(tester);
        handle.dispose();
      });

      testWidgets('PlayListPage avec morceaux', (tester) async {
        final handle = tester.ensureSemantics();

        await h.load(tester, buildSongs(5), index: 1);

        await pumpApp(tester, const PlayListPage(), theme: theme);
        await settleArtwork(tester);

        await expectGuidelines(tester);
        handle.dispose();
      });

      testWidgets('MiniPlayerWidget', (tester) async {
        final handle = tester.ensureSemantics();

        await h.load(tester, buildSongs(3));

        await pumpApp(
          tester,
          Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: MiniPlayerWidget(onTap: () {}),
            ),
          ),
          theme: theme,
        );
        await settleArtwork(tester);

        await expectGuidelines(tester);
        handle.dispose();
      });
    });
  }
}
