import 'dart:async';

import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/widget/common/artwork_thumbnail.dart';
import 'package:audio_player/widget/common/current_artwork_hero.dart';
import 'package:audio_player/widget/common/player_icon_button.dart';
import 'package:audio_player/widget/player_controls.dart';
import 'package:audio_player/widget/queue_sheet.dart';
import 'package:flutter/material.dart';

class MiniPlayerWidget extends StatelessWidget {
  static const _minHeight = 70.0;
  static const _progressHeight = 2.0;
  static const _artworkSize = 44.0;
  static const _artworkRadius = 6.0;
  static const _swipeUpVelocity = 300.0;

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
                child: GestureDetector(
                  excludeFromSemantics: true,
                  onVerticalDragEnd: _onVerticalDragEnd,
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
                                final duration =
                                    player.duration ?? Duration.zero;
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Row(
                                children: [
                                  CurrentArtworkHero(
                                    song: song,
                                    size: _artworkSize,
                                    radius: _artworkRadius,
                                    child: ArtworkThumbnail(
                                      song: song,
                                      size: _artworkSize,
                                      radius: _artworkRadius,
                                    ),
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
                                            song?.displayArtist ??
                                                Song.unknownArtist,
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
                                  PlayerIconButton(
                                    icon: Icons.queue_music,
                                    tooltip: queueSheetLabel,
                                    size: 28,
                                    compact: true,
                                    onPressed: () =>
                                        unawaited(showQueueSheet(context)),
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
              ),
            );
          },
        );
      },
    );
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    if ((details.primaryVelocity ?? 0) < -_swipeUpVelocity) onTap();
  }
}
