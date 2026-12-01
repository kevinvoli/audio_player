import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/utils/song_list_view.dart';
import 'package:flutter/material.dart';

/// Actions de file proposées dans les menus « ⋮ » des morceaux.
enum QueueAction {
  playNext('Lire ensuite'),
  addToQueue('Ajouter à la file');

  const QueueAction(this.label);

  final String label;
}

/// Entrées de menu de [QueueAction], dans l'ordre de l'énumération.
List<PopupMenuEntry<QueueAction>> queueActionMenuItems() => [
  for (final action in QueueAction.values)
    PopupMenuItem(value: action, child: Text(action.label)),
];

/// Applique [action] à [song], puis confirme (ou explique l'échec) par un
/// message court.
Future<void> applyQueueAction(
  BuildContext context,
  PlayerService service,
  QueueAction action,
  Song song,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final changed = switch (action) {
    QueueAction.playNext => await service.playNext(song),
    QueueAction.addToQueue => await service.addToQueue(song),
  };
  final title = song.displayTitle;
  final message = changed
      ? switch (action) {
          QueueAction.playNext => '« $title » sera lu ensuite',
          QueueAction.addToQueue => "« $title » ajouté à la file d'attente",
        }
      : _isCurrent(service.currentSong, song)
      ? '« $title » est en cours de lecture'
      : "Impossible d'ajouter « $title » à la file";
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
}

bool _isCurrent(Song? current, Song song) =>
    current != null && indexOfSongOrPath([current], song) >= 0;
