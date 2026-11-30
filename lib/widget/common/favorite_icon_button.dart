import 'package:audio_player/widget/common/player_icon_button.dart';
import 'package:flutter/material.dart';

/// Cœur à bascule ; [compact] pour les lignes de liste.
class FavoriteIconButton extends StatelessWidget {
  final bool isFavorite;
  final VoidCallback onPressed;
  final bool compact;

  const FavoriteIconButton({
    super.key,
    required this.isFavorite,
    required this.onPressed,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PlayerIconButton(
      icon: isFavorite ? Icons.favorite : Icons.favorite_border,
      tooltip: 'Favori',
      size: compact ? 20 : 24,
      compact: compact,
      toggled: isFavorite,
      color: isFavorite
          ? scheme.primary
          : compact
          ? scheme.onSurfaceVariant
          : null,
      onPressed: onPressed,
    );
  }
}
