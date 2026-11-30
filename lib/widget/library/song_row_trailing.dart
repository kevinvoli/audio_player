import 'package:audio_player/widget/pulsing_bars_widget.dart';
import 'package:flutter/material.dart';

class SongRowTrailing extends StatelessWidget {
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final bool isCurrent;
  final bool isPlaying;

  const SongRowTrailing({
    super.key,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.isCurrent,
    required this.isPlaying,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final primary = scheme.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          tooltip: isFavorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
          icon: Icon(
            isFavorite ? Icons.favorite : Icons.favorite_border,
            size: 20,
            color: isFavorite ? primary : scheme.onSurfaceVariant,
          ),
          onPressed: onToggleFavorite,
        ),
        SizedBox(
          width: 36,
          height: 36,
          child: isCurrent && isPlaying
              ? Center(child: PulsingBarsWidget(color: primary, size: 28))
              : Icon(
                  isCurrent ? Icons.play_circle : Icons.play_arrow_rounded,
                  size: 36,
                  color: isCurrent ? primary : null,
                ),
        ),
      ],
    );
  }
}
