import 'package:audio_player/theme/artwork_contrast.dart';
import 'package:flutter/material.dart';

/// Impose à [child] un premier plan dont le contraste est calculé sur la
/// couleur effective sous le voile de [ArtworkScrim].
class ArtworkForeground extends StatelessWidget {
  final Color? dominantColor;
  final Widget child;

  const ArtworkForeground({
    super.key,
    required this.dominantColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final foreground = artworkTextColor(scheme, dominantColor);
    return Theme(
      data: theme.copyWith(
        colorScheme: scheme.copyWith(
          onSurface: foreground,
          onSurfaceVariant: foreground.withValues(alpha: artworkSecondaryAlpha),
        ),
      ),
      child: child,
    );
  }
}

class ArtworkScrim extends StatelessWidget {
  final Widget child;

  const ArtworkScrim({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: artworkScrimColor(Theme.of(context).colorScheme),
        borderRadius: BorderRadius.circular(24),
      ),
      child: child,
    );
  }
}
