import 'package:audio_player/learning/widgets/content_profile_sheet.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/utils/current_playback.dart';
import 'package:audio_player/widget/common/song_tile.dart';
import 'package:audio_player/widget/common/swipe_to_delete.dart';
import 'package:audio_player/widget/library/song_row_trailing.dart';
import 'package:flutter/material.dart';

class LibrarySongList extends StatefulWidget {
  /// Vue affichée (filtrée / triée).
  final List<Song> shown;
  final Set<String> favorites;
  final ValueChanged<String> onToggleFavorite;
  final ValueChanged<int> onTap;
  final ValueChanged<Song> onAddToPlaylist;
  final ValueChanged<Song> onRemove;
  final ValueChanged<Song>? onPlayNext;
  final ValueChanged<Song>? onAddToQueue;
  final PlayerService? service;

  const LibrarySongList({
    super.key,
    required this.shown,
    required this.favorites,
    required this.onToggleFavorite,
    required this.onTap,
    required this.onAddToPlaylist,
    required this.onRemove,
    this.onPlayNext,
    this.onAddToQueue,
    this.service,
  });

  @override
  State<LibrarySongList> createState() => _LibrarySongListState();
}

class _LibrarySongListState extends State<LibrarySongList> {
  // Hauteur minimale d'un ListTile dense à deux lignes, sans le séparateur.
  static const _tileHeight = 64.0;
  static const _dividerHeight = 1.0;

  late final PlayerService _service = widget.service ?? PlayerService();
  late final Stream<CurrentPlayback> _playback = currentPlaybackStream(
    _service,
  );

  // Pendant le chargement d'une autre file, un retrait ne viserait plus la
  // file affichée.
  Future<bool> _canDismiss() async => !_service.isLoadingQueue.value;

  @override
  Widget build(BuildContext context) {
    final shown = widget.shown;
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final tileHeight = _tileHeight * (textScale < 1 ? 1 : textScale);

    return StreamBuilder<CurrentPlayback>(
      stream: _playback,
      initialData: (
        index: _service.currentIndex,
        playing: _service.player.playing,
      ),
      builder: (context, snapshot) {
        // `current` se relit dans le service, `playing` dans le snapshot.
        final current = _service.currentSong;
        final playing = snapshot.data?.playing ?? false;

        return ListView.builder(
          itemCount: shown.length,
          itemExtent: tileHeight + _dividerHeight,
          itemBuilder: (_, i) {
            final song = shown[i];
            final isCurrent = identical(song, current);
            return Column(
              children: [
                SwipeToDelete(
                  itemKey: song.path,
                  confirmDismiss: _canDismiss,
                  onDismissed: () => widget.onRemove(song),
                  // Lignes de hauteur fixe : pas de rétrécissement animé, qui
                  // laisserait un trou avant le saut de la liste. onRemove
                  // retire le morceau de la file de façon synchrone.
                  resizeDuration: null,
                  // La Column laisse sa hauteur libre au Dismissible : sans
                  // cette hauteur, la tuile resterait en haut de la ligne.
                  child: SizedBox(
                    height: tileHeight,
                    child: SongTile(
                      song: song,
                      isCurrent: isCurrent,
                      isPlaying: playing,
                      trailing: SongRowTrailing(
                        isFavorite: widget.favorites.contains(song.path),
                        onToggleFavorite: () =>
                            widget.onToggleFavorite(song.path),
                        isCurrent: isCurrent,
                        isPlaying: playing,
                        songTitle: song.displayTitle,
                        onPlayNext: widget.onPlayNext == null
                            ? null
                            : () => widget.onPlayNext!(song),
                        onAddToQueue: widget.onAddToQueue == null
                            ? null
                            : () => widget.onAddToQueue!(song),
                        onAddToPlaylist: () => widget.onAddToPlaylist(song),
                        onRemove: () => widget.onRemove(song),
                        onLearningProfile: () =>
                            showContentProfileSheet(context, song),
                      ),
                      onTap: () => widget.onTap(i),
                      onLongPress: () => widget.onAddToPlaylist(song),
                    ),
                  ),
                ),
                const Divider(height: _dividerHeight),
              ],
            );
          },
        );
      },
    );
  }
}
