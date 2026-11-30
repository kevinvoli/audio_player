import 'package:audio_player/theme/app_theme.dart';
import 'package:audio_player/widget/sleep_timer_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/player_harness.dart';
import '../helpers/widget_harness.dart';

void main() {
  late WidgetHarness h;

  setUpAll(registerAudioFallbacks);

  setUp(() => h = WidgetHarness());

  tearDown(() => h.dispose());

  Color? textColor(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style?.color;

  Color? iconColor(WidgetTester tester) =>
      tester.widget<Icon>(find.byIcon(Icons.bedtime)).color;

  testWidgets('inactive : texte et icône en onSurfaceVariant', (tester) async {
    await pumpApp(tester, const Scaffold(body: SleepTimerWidget()));

    expect(textColor(tester, 'Veille'), AppTheme.lightScheme.onSurfaceVariant);
    expect(iconColor(tester), AppTheme.lightScheme.onSurfaceVariant);
  });

  testWidgets('active : compte à rebours en onSurface, icône en timerActive', (
    tester,
  ) async {
    await pumpApp(tester, const Scaffold(body: SleepTimerWidget()));

    h.service.sleepTimer.start(const Duration(minutes: 5));
    await tester.pump();

    final text = tester.widget<Text>(find.text('05:00'));
    expect(text.style?.color, AppTheme.lightScheme.onSurface);
    expect(text.style?.fontWeight, FontWeight.w600);
    expect(
      iconColor(tester),
      PlayerColors.fromScheme(AppTheme.lightScheme).timerActive,
    );

    h.service.sleepTimer.cancel();
    await tester.pump();
  });
}
