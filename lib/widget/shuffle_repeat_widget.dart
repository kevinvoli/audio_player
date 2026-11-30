import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/widget/common/player_icon_button.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class ShuffleButton extends StatelessWidget {
  const ShuffleButton({super.key});

  @override
  Widget build(BuildContext context) {
    final audioService = PlayerService();
    final scheme = Theme.of(context).colorScheme;

    return StreamBuilder<bool>(
      stream: audioService.player.shuffleModeEnabledStream,
      builder: (context, snapshot) {
        final shuffleEnabled = snapshot.data ?? false;
        return PlayerIconButton(
          icon: Icons.shuffle,
          tooltip: 'Lecture aléatoire',
          toggled: shuffleEnabled,
          size: 28,
          color: shuffleEnabled ? scheme.primary : scheme.onSurfaceVariant,
          onPressed: audioService.toggleShuffle,
        );
      },
    );
  }
}

class RepeatButton extends StatelessWidget {
  const RepeatButton({super.key});

  @override
  Widget build(BuildContext context) {
    final audioService = PlayerService();
    final scheme = Theme.of(context).colorScheme;

    return StreamBuilder<LoopMode>(
      stream: audioService.player.loopModeStream,
      builder: (context, snapshot) {
        final loopMode = snapshot.data ?? LoopMode.off;

        final (icon, color, state) = switch (loopMode) {
          LoopMode.off => (Icons.repeat, scheme.onSurfaceVariant, 'désactivée'),
          LoopMode.all => (Icons.repeat, scheme.primary, 'tout'),
          LoopMode.one => (Icons.repeat_one, scheme.primary, 'morceau'),
        };

        return PlayerIconButton(
          icon: icon,
          tooltip: 'Répétition',
          semanticValue: state,
          size: 28,
          color: color,
          onPressed: audioService.cycleLoopMode,
        );
      },
    );
  }
}
