import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/widget/common/player_icon_button.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

enum PlayerControlsSize { regular, compact }

class PlayerControls extends StatelessWidget {
  final PlayerControlsSize size;

  const PlayerControls({super.key, this.size = PlayerControlsSize.regular});

  @override
  Widget build(BuildContext context) {
    final service = PlayerService();
    final player = service.player;
    final compact = size == PlayerControlsSize.compact;
    final skipSize = compact ? 28.0 : 40.0;
    final playSize = compact ? 36.0 : 60.0;

    return StreamBuilder<SequenceState>(
      stream: player.sequenceStateStream,
      builder: (context, _) => StreamBuilder<PlayerState>(
        stream: player.playerStateStream,
        builder: (context, snapshot) {
          final playerState = snapshot.data;
          final processingState = playerState?.processingState;
          final isLoading =
              processingState == ProcessingState.loading ||
              processingState == ProcessingState.buffering;
          final completed = processingState == ProcessingState.completed;
          final playing = playerState?.playing ?? false;

          return Row(
            mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              PlayerIconButton(
                icon: Icons.skip_previous,
                tooltip: 'Morceau précédent',
                size: skipSize,
                compact: compact,
                onPressed: service.seekToPrevious,
              ),
              PlayerIconButton(
                icon: completed
                    ? Icons.replay
                    : playing
                    ? Icons.pause_circle
                    : Icons.play_circle,
                tooltip: completed
                    ? 'Rejouer'
                    : playing
                    ? 'Pause'
                    : 'Lecture',
                size: playSize,
                compact: compact,
                color: compact ? Theme.of(context).colorScheme.primary : null,
                onPressed: isLoading ? null : service.togglePlayPause,
              ),
              PlayerIconButton(
                icon: Icons.skip_next,
                tooltip: 'Morceau suivant',
                size: skipSize,
                compact: compact,
                onPressed: player.hasNext ? service.seekToNext : null,
              ),
            ],
          );
        },
      ),
    );
  }
}
