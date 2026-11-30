import 'dart:math' as math;

import 'package:audio_player/theme/app_theme.dart';
import 'package:audio_player/theme/artwork_contrast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  const white = Color(0xFFFFFFFF);
  const black = Color(0xFF000000);
  const yellow = Color(0xFFFFEB3B);

  group('onArtworkColor', () {
    test('fond blanc : premier plan sombre', () {
      final fg = onArtworkColor(white);

      expect(fg, AppTheme.lightScheme.onSurface);
      expect(contrastRatio(fg, white), greaterThanOrEqualTo(4.5));
    });

    test('fond noir : premier plan clair', () {
      final fg = onArtworkColor(black);

      expect(fg, AppTheme.darkScheme.onSurface);
      expect(contrastRatio(fg, black), greaterThanOrEqualTo(4.5));
    });

    test('fond jaune : premier plan sombre', () {
      expect(onArtworkColor(yellow), AppTheme.lightScheme.onSurface);
    });
  });

  group('contraste du titre sous le voile', () {
    final schemes = {
      'clair': AppTheme.lightScheme,
      'sombre': AppTheme.darkScheme,
    };
    final dominants = <String, Color?>{
      'pochette blanche': white,
      'pochette jaune': yellow,
      'pochette noire': black,
      'pochette rouge': const Color(0xFFD32F2F),
      'repli primaryContainer': null,
    };

    for (final MapEntry(key: schemeName, value: scheme) in schemes.entries) {
      for (final MapEntry(key: label, value: dominant) in dominants.entries) {
        test('thème $schemeName, $label : >= 4,5:1', () {
          final background = artworkTextBackground(scheme, dominant);
          final title = artworkTextColor(scheme, dominant);
          final secondary = Color.alphaBlend(
            title.withValues(alpha: artworkSecondaryAlpha),
            background,
          );

          expect(contrastRatio(title, background), greaterThanOrEqualTo(4.5));
          expect(
            contrastRatio(secondary, background),
            greaterThanOrEqualTo(4.5),
          );
        });

        test('thème $schemeName, $label : marqueurs A-B >= 3:1', () {
          final background = artworkTextBackground(scheme, dominant);
          final colors = PlayerColors.fromScheme(scheme);

          expect(
            contrastRatio(colors.loopStart, background),
            greaterThanOrEqualTo(3),
          );
          expect(
            contrastRatio(colors.loopEnd, background),
            greaterThanOrEqualTo(3),
          );
        });

        test('thème $schemeName, $label : minuterie active lisible', () {
          final background = artworkTextBackground(scheme, dominant);
          final colors = PlayerColors.fromScheme(scheme);

          expect(
            contrastRatio(colors.timerActive, background),
            greaterThanOrEqualTo(3),
          );
          expect(
            contrastRatio(scheme.onSurface, background),
            greaterThanOrEqualTo(4.5),
          );
        });
      }
    }
  });

  group('fonctions de calcul', () {
    final scheme = AppTheme.lightScheme;

    test('haut du dégradé : mélange à moitié avec surface', () {
      expect(
        artworkGradientTop(scheme, yellow),
        Color.lerp(scheme.surface, yellow, 0.5),
      );
    });

    test('sans couleur dominante : repli sur primaryContainer', () {
      expect(
        artworkGradientTop(scheme, null),
        Color.lerp(scheme.surface, scheme.primaryContainer, 0.5),
      );
    });

    test('voile : surface à 70 % d\'opacité', () {
      expect(artworkScrimColor(scheme), scheme.surface.withValues(alpha: 0.7));
    });

    test('couleur sous le voile : voile posé sur le haut du dégradé', () {
      expect(
        artworkTextBackground(scheme, yellow),
        Color.alphaBlend(
          artworkScrimColor(scheme),
          artworkGradientTop(scheme, yellow),
        ),
      );
    });
  });
}
