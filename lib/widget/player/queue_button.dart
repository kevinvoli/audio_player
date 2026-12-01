import 'package:audio_player/widget/queue_sheet.dart';
import 'package:flutter/material.dart';

/// Bouton « File d'attente » du lecteur plein écran, de même style que
/// `LyricsToggleButton`.
class QueueButton extends StatelessWidget {
  final VoidCallback onPressed;

  const QueueButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.queue_music),
      label: const Text(queueSheetLabel),
      style: TextButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}
