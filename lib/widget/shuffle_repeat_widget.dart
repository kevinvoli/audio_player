import 'package:audio_player/services/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class ShuffleRepeatWidget extends StatelessWidget {
  const ShuffleRepeatWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final audioService = AudioService();
    final player = audioService.player;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // --- BOUTON SHUFFLE ---
        StreamBuilder<bool>(
          stream: player.shuffleModeEnabledStream,
          builder: (context, snapshot) {
            final shuffleEnabled = snapshot.data ?? false;
            return IconButton(
              onPressed: () async {
                await player.setShuffleModeEnabled(!shuffleEnabled);
                if (!shuffleEnabled) await player.shuffle();
              },
              icon: Icon(
                Icons.shuffle,
                color: shuffleEnabled ? Colors.purpleAccent : Colors.white38,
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
                Colors.white38,
                'Répétition désactivée',
              ),
              LoopMode.all => (
                Icons.repeat,
                Colors.purpleAccent,
                'Répéter tout',
              ),
              LoopMode.one => (
                Icons.repeat_one,
                Colors.purpleAccent,
                'Répéter le morceau',
              ),
            };

            return IconButton(
              onPressed: () {
                final next = switch (loopMode) {
                  LoopMode.off => LoopMode.all,
                  LoopMode.all => LoopMode.one,
                  LoopMode.one => LoopMode.off,
                };
                player.setLoopMode(next);
              },
              icon: Icon(icon, color: color, size: 28),
              tooltip: tooltip,
            );
          },
        ),
      ],
    );
  }
}
