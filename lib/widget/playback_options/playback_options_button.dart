import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/widget/common/player_icon_button.dart';
import 'package:flutter/material.dart';

/// Bouton d'ouverture des options de lecture ; une pastille signale une
/// minuterie, une boucle A-B ou une vitesse différente de 1x.
class PlaybackOptionsButton extends StatelessWidget {
  static const activeLabel = 'réglages actifs';

  final VoidCallback onPressed;

  const PlaybackOptionsButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final service = PlayerService();
    final scheme = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: Listenable.merge([
        service.sleepTimer.deadline,
        service.abLoop.loop,
      ]),
      builder: (context, _) => StreamBuilder<double>(
        stream: service.player.speedStream,
        initialData: service.player.speed,
        builder: (context, speed) {
          final active =
              service.sleepTimer.deadline.value != null ||
              service.abLoop.loop.value != null ||
              (speed.data ?? 1.0) != 1.0;
          return Badge(
            isLabelVisible: active,
            backgroundColor: scheme.primary,
            child: PlayerIconButton(
              icon: Icons.tune,
              tooltip: 'Options de lecture',
              semanticValue: active ? activeLabel : null,
              size: 24,
              color: scheme.onSurface,
              onPressed: onPressed,
            ),
          );
        },
      ),
    );
  }
}
