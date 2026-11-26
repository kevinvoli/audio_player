import 'package:audio_player/services/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

class MiniPlayerWidget extends StatelessWidget {
  final VoidCallback onTap;

  const MiniPlayerWidget({super.key, required this.onTap});

  Widget _placeholder(BuildContext context) => Container(
    width: 44,
    height: 44,
    color: Theme.of(context).colorScheme.primaryContainer,
    child: const Icon(Icons.music_note, size: 22),
  );

  @override
  Widget build(BuildContext context) {
    final audioService = AudioService();
    final player = audioService.player;

    if (audioService.musics.isEmpty) return const SizedBox.shrink();

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 70,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          boxShadow: [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Column(
          children: [
            // barre de progression fine (non interactive)
            StreamBuilder<Duration>(
              stream: player.positionStream,
              builder: (context, snapshot) {
                final position = snapshot.data ?? Duration.zero;
                final duration = player.duration ?? Duration.zero;
                final ratio = duration.inMilliseconds > 0
                    ? (position.inMilliseconds / duration.inMilliseconds).clamp(
                        0.0,
                        1.0,
                      )
                    : 0.0;
                return LinearProgressIndicator(
                  value: ratio,
                  minHeight: 2,
                  backgroundColor: Colors.transparent,
                  color: Theme.of(context).colorScheme.primary,
                );
              },
            ),

            // contenu du mini-player
            Expanded(
              child: StreamBuilder<int?>(
                stream: player.currentIndexStream,
                builder: (context, indexSnapshot) {
                  final index = indexSnapshot.data ?? audioService.currentIndex;
                  final song =
                      (index >= 0 && index < audioService.musics.length)
                      ? audioService.musics[index]
                      : audioService.currentSong;

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        // jaquette
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: (song?.picture != null)
                              ? Image.memory(
                                  song!.picture!.bytes,
                                  width: 44,
                                  height: 44,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      _placeholder(context),
                                )
                              : _placeholder(context),
                        ),
                        const SizedBox(width: 12),

                        // titre + artiste
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                song?.title ?? 'Sans titre',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                song?.artist ?? 'Artiste inconnu',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Theme.of(context).colorScheme.onSurface
                                      .withValues(alpha: 0.6),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // boutons précédent / play-pause / suivant
                        StreamBuilder<SequenceState?>(
                          stream: player.sequenceStateStream,
                          builder: (context, seqSnapshot) {
                            return StreamBuilder<PlayerState>(
                              stream: player.playerStateStream,
                              builder: (context, stateSnapshot) {
                                final playing =
                                    stateSnapshot.data?.playing ?? false;
                                final isLoading =
                                    stateSnapshot.data?.processingState ==
                                        ProcessingState.loading ||
                                    stateSnapshot.data?.processingState ==
                                        ProcessingState.buffering;

                                return Row(
                                  children: [
                                    IconButton(
                                      onPressed: player.hasPrevious
                                          ? AudioService().seekToPrevious
                                          : null,
                                      icon: const Icon(Icons.skip_previous),
                                      iconSize: 28,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                        minWidth: 36,
                                        minHeight: 36,
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: isLoading
                                          ? null
                                          : AudioService().togglePlayPause,
                                      icon: Icon(
                                        playing
                                            ? Icons.pause_circle_filled
                                            : Icons.play_circle_filled,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                      ),
                                      iconSize: 36,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                        minWidth: 40,
                                        minHeight: 40,
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: player.hasNext
                                          ? AudioService().seekToNext
                                          : null,
                                      icon: const Icon(Icons.skip_next),
                                      iconSize: 28,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                        minWidth: 36,
                                        minHeight: 36,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            );
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
