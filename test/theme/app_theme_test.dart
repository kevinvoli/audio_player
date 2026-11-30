import 'package:audio_player/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final themes = {'clair': AppTheme.light(), 'sombre': AppTheme.dark()};

  for (final MapEntry(key: name, value: theme) in themes.entries) {
    group('thème $name', () {
      test('PlayerColors dérivé du schéma', () {
        final colors = theme.extension<PlayerColors>()!;
        expect(colors.loopStart, theme.colorScheme.tertiary);
        expect(colors.loopEnd, theme.colorScheme.onTertiaryContainer);
        expect(colors.timerActive, theme.colorScheme.secondary);
      });

      test('Material 3 et transitions de pages', () {
        final builders = theme.pageTransitionsTheme.builders;
        expect(theme.useMaterial3, isTrue);
        expect(
          builders[TargetPlatform.android],
          isA<ZoomPageTransitionsBuilder>(),
        );
        expect(
          builders[TargetPlatform.iOS],
          isA<CupertinoPageTransitionsBuilder>(),
        );
      });
    });
  }

  test('schémas dérivés de la graine teal', () {
    expect(
      AppTheme.light().colorScheme,
      ColorScheme.fromSeed(seedColor: Colors.teal),
    );
    expect(
      AppTheme.dark().colorScheme,
      ColorScheme.fromSeed(seedColor: Colors.teal, brightness: Brightness.dark),
    );
    expect(AppTheme.light().colorScheme.brightness, Brightness.light);
    expect(AppTheme.dark().colorScheme.brightness, Brightness.dark);
  });

  group('PlayerColors', () {
    const a = PlayerColors(
      loopStart: Color(0xFF000000),
      loopEnd: Color(0xFF000000),
      timerActive: Color(0xFF000000),
    );
    const b = PlayerColors(
      loopStart: Color(0xFFFFFFFF),
      loopEnd: Color(0xFFFFFFFF),
      timerActive: Color(0xFFFFFFFF),
    );

    test('copyWith remplace uniquement les champs donnés', () {
      final copy = a.copyWith(loopEnd: b.loopEnd);

      expect(copy.loopStart, a.loopStart);
      expect(copy.loopEnd, b.loopEnd);
      expect(copy.timerActive, a.timerActive);
    });

    test('lerp interpole chaque champ', () {
      final mid = a.lerp(b, 0.5);

      expect(mid.loopStart, Color.lerp(a.loopStart, b.loopStart, 0.5));
      expect(mid.loopEnd, Color.lerp(a.loopEnd, b.loopEnd, 0.5));
      expect(mid.timerActive, Color.lerp(a.timerActive, b.timerActive, 0.5));
      expect(a.lerp(b, 0).loopStart, a.loopStart);
      expect(a.lerp(b, 1).timerActive, b.timerActive);
    });

    test('lerp vers une autre extension : inchangé', () {
      expect(a.lerp(null, 0.5), a);
    });
  });

  group('PlayerColors.of', () {
    Future<PlayerColors> read(WidgetTester tester, ThemeData theme) async {
      late PlayerColors result;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              result = PlayerColors.of(context);
              return const SizedBox();
            },
          ),
        ),
      );
      return result;
    }

    testWidgets('lit l\'extension du thème', (tester) async {
      final custom = PlayerColors.fromScheme(
        AppTheme.light().colorScheme,
      ).copyWith(loopStart: const Color(0xFF123456));
      final result = await read(
        tester,
        AppTheme.light().copyWith(extensions: [custom]),
      );

      expect(result.loopStart, const Color(0xFF123456));
    });

    testWidgets('sans extension : repli sur le schéma courant', (tester) async {
      final scheme = ColorScheme.fromSeed(seedColor: Colors.orange);
      final result = await read(tester, ThemeData(colorScheme: scheme));

      expect(result.loopStart, scheme.tertiary);
      expect(result.loopEnd, scheme.onTertiaryContainer);
      expect(result.timerActive, scheme.secondary);
    });
  });
}
