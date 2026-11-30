import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/widget/common/player_icon_button.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

enum PlayerControlsSize { regular, compact, large }

class PlayerControls extends StatelessWidget {
  final PlayerControlsSize size;

  /// Boutons posés de part et d'autre de précédent / lecture / suivant.
  final Widget? leading;
  final Widget? trailing;

  const PlayerControls({
    super.key,
    this.size = PlayerControlsSize.regular,
    this.leading,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final service = PlayerService();
    final player = service.player;
    final compact = size == PlayerControlsSize.compact;
    final large = size == PlayerControlsSize.large;
    final skipSize = compact ? 28.0 : 40.0;
    final playSize = compact
        ? 36.0
        : large
        ? 72.0
        : 60.0;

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

          final row = Row(
            mainAxisSize: compact || large
                ? MainAxisSize.min
                : MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ?leading,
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
                compact: compact || large,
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
              ?trailing,
            ],
          );
          // Sous 320 dp la rangée de cinq boutons ne tient plus : elle rétrécit.
          return large ? FittedBox(fit: BoxFit.scaleDown, child: row) : row;
        },
      ),
    );
  }
}
