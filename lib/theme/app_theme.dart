import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const Color seedColor = Colors.teal;

  static final ColorScheme lightScheme = ColorScheme.fromSeed(
    seedColor: seedColor,
  );
  static final ColorScheme darkScheme = ColorScheme.fromSeed(
    seedColor: seedColor,
    brightness: Brightness.dark,
  );

  static ThemeData light() => _build(lightScheme);

  static ThemeData dark() => _build(darkScheme);

  static ThemeData _build(ColorScheme scheme) => ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    extensions: [PlayerColors.fromScheme(scheme)],
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: ZoomPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
  );
}

@immutable
class PlayerColors extends ThemeExtension<PlayerColors> {
  final Color loopStart;
  final Color loopEnd;
  final Color timerActive;

  const PlayerColors({
    required this.loopStart,
    required this.loopEnd,
    required this.timerActive,
  });

  factory PlayerColors.fromScheme(ColorScheme scheme) => PlayerColors(
    loopStart: scheme.tertiary,
    loopEnd: scheme.onTertiaryContainer,
    timerActive: scheme.secondary,
  );

  /// Retombe sur le schéma courant quand le thème n'a pas été construit par
  /// [AppTheme] (MaterialApp nu, notamment dans les tests).
  static PlayerColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<PlayerColors>() ??
        PlayerColors.fromScheme(theme.colorScheme);
  }

  @override
  PlayerColors copyWith({
    Color? loopStart,
    Color? loopEnd,
    Color? timerActive,
  }) => PlayerColors(
    loopStart: loopStart ?? this.loopStart,
    loopEnd: loopEnd ?? this.loopEnd,
    timerActive: timerActive ?? this.timerActive,
  );

  @override
  PlayerColors lerp(ThemeExtension<PlayerColors>? other, double t) {
    if (other is! PlayerColors) return this;
    return PlayerColors(
      loopStart: Color.lerp(loopStart, other.loopStart, t)!,
      loopEnd: Color.lerp(loopEnd, other.loopEnd, t)!,
      timerActive: Color.lerp(timerActive, other.timerActive, t)!,
    );
  }
}
