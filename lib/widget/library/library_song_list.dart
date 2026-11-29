import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/widget/common/song_tile.dart';
import 'package:audio_player/widget/common/swipe_to_delete.dart';
import 'package:audio_player/widget/library/song_row_trailing.dart';
import 'package:flutter/material.dart';

class LibrarySongList extends StatelessWidget {
  /// Vue affichée (filtrée / triée).
  final List<Song> shown;
  final Set<String> favorites;
  final ValueChanged<String> onToggleFavorite;
  final ValueChanged<int> onTap;
  final ValueChanged<Song> onLongPress;
  final ValueChanged<Song> onRemove;

  const LibrarySongList({
    super.key,
    required this.shown,
    required this.favorites,
    required this.onToggleFavorite,
    required this.onTap,
    required this.onLongPress,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final service = PlayerService();
    final player = service.player;

    return StreamBuilder<int?>(
      stream: service.stableIndexStream,
      initialData: service.currentIndex,
      builder: (context, _) => StreamBuilder<bool>(
        stream: player.playingStream,
        initialData: player.playing,
        builder: (context, playingSnapshot) {
          final current = service.currentSong;
          final playing = playingSnapshot.data ?? false;

          return ListView.separated(
            itemCount: shown.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final song = shown[i];
              final isCurrent = identical(song, current);
              return SwipeToDelete(
                itemKey: song.path,
                onDismissed: () => onRemove(song),
                child: SongTile(
                  song: song,
                  isCurrent: isCurrent,
                  isPlaying: playing,
                  trailing: SongRowTrailing(
                    isFavorite: favorites.contains(song.path),
                    onToggleFavorite: () => onToggleFavorite(song.path),
                    isCurrent: isCurrent,
                    isPlaying: playing,
                  ),
                  onTap: () => onTap(i),
                  onLongPress: () => onLongPress(song),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
