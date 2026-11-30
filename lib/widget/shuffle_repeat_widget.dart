import 'package:audio_player/services/player_service.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class ShuffleRepeatWidget extends StatelessWidget {
  const ShuffleRepeatWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final audioService = PlayerService();
    final player = audioService.player;
    final scheme = Theme.of(context).colorScheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // --- BOUTON SHUFFLE ---
        StreamBuilder<bool>(
          stream: player.shuffleModeEnabledStream,
          builder: (context, snapshot) {
            final shuffleEnabled = snapshot.data ?? false;
            return IconButton(
              onPressed: audioService.toggleShuffle,
              icon: Icon(
                Icons.shuffle,
                color: shuffleEnabled
                    ? scheme.primary
                    : scheme.onSurfaceVariant,
                size: 28,
              ),
              tooltip: shuffleEnabled
                  ? 'Lecture aléatoire activée'
                  : 'Lecture aléatoire désactivée',
            );
          },
        ),

        const SizedBox(width: 20),

        // --- BOUTON REPEAT ---
        StreamBuilder<LoopMode>(
          stream: player.loopModeStream,
          builder: (context, snapshot) {
            final loopMode = snapshot.data ?? LoopMode.off;

            final (icon, color, tooltip) = switch (loopMode) {
              LoopMode.off => (
                Icons.repeat,
                scheme.onSurfaceVariant,
                'Répétition désactivée',
              ),
              LoopMode.all => (Icons.repeat, scheme.primary, 'Répéter tout'),
              LoopMode.one => (
                Icons.repeat_one,
                scheme.primary,
                'Répéter le morceau',
              ),
            };

            return IconButton(
              onPressed: audioService.cycleLoopMode,
              icon: Icon(icon, color: color, size: 28),
              tooltip: tooltip,
            );
          },
        ),
      ],
    );
  }
}
