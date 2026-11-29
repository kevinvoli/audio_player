import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/widget/common/artwork_thumbnail.dart';
import 'package:audio_player/widget/player_controls.dart';
import 'package:flutter/material.dart';

class MiniPlayerWidget extends StatelessWidget {
  final VoidCallback onTap;

  const MiniPlayerWidget({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final service = PlayerService();
    final player = service.player;
    final scheme = Theme.of(context).colorScheme;

    return ValueListenableBuilder<List<Song>>(
      valueListenable: service.queue,
      builder: (context, songs, _) {
        if (songs.isEmpty) return const SizedBox.shrink();

        return GestureDetector(
          onTap: onTap,
          child: Container(
            height: 70,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 8,
                  offset: Offset(0, -2),
                ),
              ],
            ),
            child: Column(
              children: [
                StreamBuilder<Duration>(
                  stream: player.positionStream,
                  builder: (context, snapshot) {
                    final position = snapshot.data ?? Duration.zero;
                    final duration = player.duration ?? Duration.zero;
                    final ratio = duration.inMilliseconds > 0
                        ? (position.inMilliseconds / duration.inMilliseconds)
                              .clamp(0.0, 1.0)
                        : 0.0;
                    return LinearProgressIndicator(
                      value: ratio,
                      minHeight: 2,
                      backgroundColor: Colors.transparent,
                      color: scheme.primary,
                    );
                  },
                ),
                Expanded(
                  child: StreamBuilder<int?>(
                    stream: service.stableIndexStream,
                    initialData: service.currentIndex,
                    builder: (context, _) {
                      final song = service.currentSong;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            ArtworkThumbnail(song: song, size: 44, radius: 6),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    song?.displayTitle ?? 'Sans titre',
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
                                      color: scheme.onSurface.withValues(
                                        alpha: 0.6,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const PlayerControls(
                              size: PlayerControlsSize.compact,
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
      },
    );
  }
}
