import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/widget/common/artwork_thumbnail.dart';
import 'package:audio_player/widget/player_controls.dart';
import 'package:flutter/material.dart';

class MiniPlayerWidget extends StatelessWidget {
  static const _minHeight = 70.0;
  static const _progressHeight = 2.0;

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

        return StreamBuilder<int?>(
          stream: service.stableIndexStream,
          initialData: service.currentIndex,
          builder: (context, _) {
            final song = service.currentSong;
            final title = song?.displayTitle ?? 'Sans titre';
            return DecoratedBox(
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: scheme.shadow.withValues(alpha: 0.26),
                    blurRadius: 8,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Semantics(
                container: true,
                button: true,
                label: 'Ouvrir le lecteur : $title',
                child: Material(
                  color: scheme.surfaceContainerHighest,
                  child: InkWell(
                    onTap: onTap,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ExcludeSemantics(
                          child: StreamBuilder<Duration>(
                            stream: player.positionStream,
                            builder: (context, snapshot) {
                              final position = snapshot.data ?? Duration.zero;
                              final duration = player.duration ?? Duration.zero;
                              final ratio = duration.inMilliseconds > 0
                                  ? (position.inMilliseconds /
                                            duration.inMilliseconds)
                                        .clamp(0.0, 1.0)
                                  : 0.0;
                              return LinearProgressIndicator(
                                value: ratio,
                                minHeight: _progressHeight,
                                backgroundColor: Colors.transparent,
                                color: scheme.primary,
                              );
                            },
                          ),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: _minHeight - _progressHeight,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Row(
                              children: [
                                ArtworkThumbnail(
                                  song: song,
                                  size: 44,
                                  radius: 6,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: ExcludeSemantics(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          title,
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
                                            fontSize: 12,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const PlayerControls(
                                  size: PlayerControlsSize.compact,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
