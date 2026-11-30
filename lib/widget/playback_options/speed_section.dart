import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/utils/formatters.dart';
import 'package:audio_player/widget/playback_options/options_section.dart';
import 'package:flutter/material.dart';

const playbackSpeeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

class SpeedSection extends StatelessWidget {
  const SpeedSection({super.key});

  @override
  Widget build(BuildContext context) {
    final service = PlayerService();

    return OptionsSection(
      title: 'Vitesse de lecture',
      child: StreamBuilder<double>(
        stream: service.player.speedStream,
        initialData: service.player.speed,
        builder: (context, snapshot) {
          final current = snapshot.data ?? 1.0;
          return Wrap(
            spacing: 8,
            children: [
              for (final speed in playbackSpeeds)
                ChoiceChip(
                  label: Text(formatSpeed(speed)),
                  selected: (speed - current).abs() < 0.01,
                  onSelected: (_) => service.setSpeed(speed),
                ),
            ],
          );
        },
      ),
    );
  }
}
