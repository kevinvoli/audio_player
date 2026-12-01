import 'dart:async';

import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/utils/current_playback.dart';
import 'package:audio_player/widget/common/empty_state.dart';
import 'package:audio_player/widget/common/playback_error.dart';
import 'package:audio_player/widget/common/player_icon_button.dart';
import 'package:audio_player/widget/common/song_tile.dart';
import 'package:audio_player/widget/common/swipe_to_delete.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

const queueSheetLabel = "File d'attente";

/// Feuille « File d'attente » : l'ordre de lecture, réordonnable, avec le
/// morceau courant mis en avant.
///
/// [context] doit se situer au-dessus de `ArtworkForeground` : la feuille
/// capture le thème de son contexte, et celui du lecteur altère les couleurs
/// de texte.
Future<void> showQueueSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (_) => const QueueSheet(),
);

class QueueSheet extends StatefulWidget {
  final PlayerService? service;

  const QueueSheet({super.key, this.service});

  @override
  State<QueueSheet> createState() => _QueueSheetState();
}

class _QueueSheetState extends State<QueueSheet> {
  static const _heightShare = 0.75;

  late final PlayerService _service = widget.service ?? PlayerService();
  late final Stream<CurrentPlayback> _playback = currentPlaybackStream(
    _service,
  );

  // `ReorderableListView` donne la position d'insertion avant retrait de la
  // ligne déplacée : elle est décalée d'un cran vers le bas.
  void _reorder(int oldPosition, int newPosition) {
    final target = newPosition > oldPosition ? newPosition - 1 : newPosition;
    unawaited(_service.moveInQueue(oldPosition, target));
  }

  // Pendant le chargement d'une autre file, un retrait ne viserait plus la
  // file affichée.
  Future<bool> _canDismiss() async => !_service.isLoadingQueue.value;

  Future<void> _play(int queueIndex) async {
    try {
      await _service.seekToIndex(queueIndex);
    } on PlayerException {
      if (mounted) showPlaybackError(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => SizedBox(
        height: box.maxHeight * _heightShare,
        child: ListenableBuilder(
          listenable: Listenable.merge([
            _service.queueState,
            _service.playOrder,
          ]),
          builder: (context, _) {
            if (_service.isRestoring.value) {
              return const Center(child: CircularProgressIndicator());
            }
            final songs = _service.queue.value;
            if (songs.isEmpty) {
              return const EmptyState(
                icon: Icons.queue_music,
                title: "File d'attente vide",
                subtitle: "Ajoutez des morceaux depuis la Bibliothèque",
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(songs.length),
                Expanded(child: _list(songs, _service.playOrder.value)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header(int count) {
    final theme = Theme.of(context);
    return StreamBuilder<bool>(
      stream: _service.player.shuffleModeEnabledStream,
      initialData: _service.player.shuffleModeEnabled,
      builder: (context, snapshot) {
        final shuffled = snapshot.data ?? false;
        final summary = count == 1 ? '1 morceau' : '$count morceaux';
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(queueSheetLabel, style: theme.textTheme.titleLarge),
              ),
              Text(
                shuffled ? '$summary · Ordre aléatoire' : summary,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _list(List<Song> songs, List<int> order) {
    return StreamBuilder<CurrentPlayback>(
      stream: _playback,
      initialData: (
        index: _service.currentIndex,
        playing: _service.player.playing,
      ),
      builder: (context, snapshot) {
        final playing = snapshot.data?.playing ?? false;
        return ReorderableListView.builder(
          buildDefaultDragHandles: false,
          // `useSafeArea` ne protège pas le bas : la barre de navigation
          // système recouvrirait la dernière ligne.
          padding: EdgeInsets.only(
            bottom: 16 + MediaQuery.viewPaddingOf(context).bottom,
          ),
          itemCount: order.length,
          onReorder: _reorder,
          itemBuilder: (context, position) {
            final queueIndex = order[position];
            final song = songs[queueIndex];
            return _QueueRow(
              // Une session restaurée peut porter deux fois le même chemin :
              // la clé suit l'instance du morceau.
              key: ObjectKey(song),
              song: song,
              position: position,
              isCurrent: queueIndex == _service.currentIndex,
              isPlaying: playing,
              onTap: () => unawaited(_play(queueIndex)),
              onRemove: () => unawaited(_service.removeAt(queueIndex)),
              canDismiss: _canDismiss,
            );
          },
        );
      },
    );
  }
}

class _QueueRow extends StatelessWidget {
  final Song song;
  final int position;
  final bool isCurrent;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback onRemove;
  final Future<bool> Function() canDismiss;

  const _QueueRow({
    super.key,
    required this.song,
    required this.position,
    required this.isCurrent,
    required this.isPlaying,
    required this.onTap,
    required this.onRemove,
    required this.canDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final title = song.displayTitle;
    return SwipeToDelete(
      itemKey: song.path,
      confirmDismiss: canDismiss,
      onDismissed: onRemove,
      child: SongTile(
        song: song,
        isCurrent: isCurrent,
        isPlaying: isPlaying,
        onTap: onTap,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PlayerIconButton(
              icon: Icons.close,
              tooltip: "Retirer « $title » de la file",
              size: 24,
              compact: true,
              onPressed: onRemove,
            ),
            Semantics(
              label: "Déplacer « $title »",
              child: ReorderableDragStartListener(
                index: position,
                child: const SizedBox.square(
                  dimension: kMinInteractiveDimension,
                  child: Icon(Icons.drag_handle),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
