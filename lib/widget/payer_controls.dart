import 'package:audio_player/services/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class PlayerControls extends StatelessWidget {
  const PlayerControls({super.key});

  @override
  Widget build(BuildContext context) {
    final audioService = AudioService();
    return StreamBuilder<SequenceState?>(
      stream: audioService.player.sequenceStateStream,
      builder: (context, seqSnapshot) {
        final hasPrevious = audioService.player.hasPrevious;
        final hasNext = audioService.player.hasNext;

        return StreamBuilder<PlayerState>(
          stream: audioService.player.playerStateStream,
          builder: (context, snapshot) {
            final playerState = snapshot.data;
            final playing = playerState?.playing ?? false;
            final processingState = playerState?.processingState;

            final isLoading =
                processingState == ProcessingState.loading ||
                processingState == ProcessingState.buffering;
            final completed = processingState == ProcessingState.completed;

            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: hasPrevious ? audioService.seekToPrevious : null,
                  icon: const Icon(Icons.skip_previous, size: 40),
                ),

                IconButton(
                  onPressed: isLoading
                      ? null
                      : () => audioService.togglePlayPause(),
                  icon: Icon(
                    completed
                        ? Icons.replay
                        : playing
                        ? Icons.pause_circle
                        : Icons.play_circle,
                    size: 60,
                  ),
                ),

                IconButton(
                  onPressed: hasNext ? audioService.seekToNext : null,
                  icon: const Icon(Icons.skip_next, size: 40),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
