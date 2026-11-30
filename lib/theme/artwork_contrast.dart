import 'package:audio_player/theme/app_theme.dart';
import 'package:flutter/material.dart';

const double artworkBlendWeight = 0.5;
const double artworkScrimAlpha = 0.7;
const double artworkSecondaryAlpha = 0.8;

/// Premier plan lisible sur [bg] : texte clair du schéma sombre sur fond
/// sombre, texte foncé du schéma clair sinon.
Color onArtworkColor(Color bg) =>
    ThemeData.estimateBrightnessForColor(bg) == Brightness.dark
    ? AppTheme.darkScheme.onSurface
    : AppTheme.lightScheme.onSurface;

/// Haut du dégradé : la couleur dominante (ou `primaryContainer` à défaut)
/// mélangée à `surface`.
Color artworkGradientTop(ColorScheme scheme, Color? dominant) => Color.lerp(
  scheme.surface,
  dominant ?? scheme.primaryContainer,
  artworkBlendWeight,
)!;

Color artworkScrimColor(ColorScheme scheme) =>
    scheme.surface.withValues(alpha: artworkScrimAlpha);

/// Couleur effective derrière le texte : le voile posé sur le haut du dégradé.
Color artworkTextBackground(ColorScheme scheme, Color? dominant) =>
    Color.alphaBlend(
      artworkScrimColor(scheme),
      artworkGradientTop(scheme, dominant),
    );

Color artworkTextColor(ColorScheme scheme, Color? dominant) =>
    onArtworkColor(artworkTextBackground(scheme, dominant));
