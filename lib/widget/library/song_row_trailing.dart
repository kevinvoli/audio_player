import 'package:audio_player/widget/common/player_icon_button.dart';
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
        PlayerIconButton(
          icon: isFavorite ? Icons.favorite : Icons.favorite_border,
          tooltip: 'Favori',
          toggled: isFavorite,
          size: 20,
          compact: true,
          color: isFavorite ? primary : scheme.onSurfaceVariant,
          onPressed: onToggleFavorite,
        ),
        ExcludeSemantics(
          child: SizedBox(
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
        ),
      ],
    );
  }
}
