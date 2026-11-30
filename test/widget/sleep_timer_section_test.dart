import 'package:audio_player/theme/app_theme.dart';
import 'package:audio_player/widget/playback_options/sleep_timer_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/player_harness.dart';
import '../helpers/widget_harness.dart';

void main() {
  late WidgetHarness h;

  setUpAll(registerAudioFallbacks);

  setUp(() => h = WidgetHarness());

  tearDown(() => h.dispose());

  Future<void> pumpSection(WidgetTester tester) =>
      pumpApp(tester, const Scaffold(body: SleepTimerSection()));

  testWidgets(
    'inactive : durées proposées, ni compte à rebours ni annulation',
    (tester) async {
      await pumpSection(tester);

      for (final minutes in sleepTimerMinutes) {
        expect(find.text('$minutes min'), findsOneWidget);
      }
      expect(find.textContaining('Temps restant'), findsNothing);
      expect(find.text('Annuler la minuterie'), findsNothing);
      expect(find.byIcon(Icons.bedtime), findsNothing);
    },
  );

  testWidgets('choisir une durée lance la minuterie', (tester) async {
    await pumpSection(tester);

    await tester.tap(find.text('30 min'));
    await tester.pump();

    expect(h.service.sleepTimer.deadline.value, isNotNull);
    expect(find.text('Temps restant : 30:00'), findsOneWidget);

    h.service.sleepTimer.cancel();
    await tester.pump();
  });

  testWidgets('active : temps restant en onSurface, icône en timerActive', (
    tester,
  ) async {
    await pumpSection(tester);

    h.service.sleepTimer.start(const Duration(minutes: 5));
    await tester.pump();

    final text = tester.widget<Text>(find.text('Temps restant : 05:00'));
    expect(text.style?.color, AppTheme.lightScheme.onSurface);
    expect(text.style?.fontWeight, FontWeight.w600);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.bedtime)).color,
      PlayerColors.fromScheme(AppTheme.lightScheme).timerActive,
    );

    h.service.sleepTimer.cancel();
    await tester.pump();
  });

  testWidgets('annuler la minuterie', (tester) async {
    await pumpSection(tester);
    h.service.sleepTimer.start(const Duration(minutes: 5));
    await tester.pump();

    await tester.tap(find.text('Annuler la minuterie'));
    await tester.pump();

    expect(h.service.sleepTimer.deadline.value, isNull);
    expect(find.textContaining('Temps restant'), findsNothing);
  });
}
