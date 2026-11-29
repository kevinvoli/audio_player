import 'package:audio_player/utils/song_list_view.dart';
import 'package:flutter/material.dart';

class SortMenuButton extends StatelessWidget {
  final SortMode value;
  final ValueChanged<SortMode> onSelected;

  const SortMenuButton({
    super.key,
    required this.value,
    required this.onSelected,
  });

  static const _labels = {
    SortMode.byDefault: 'Ordre de chargement',
    SortMode.byTitle: 'Par titre',
    SortMode.byArtist: 'Par artiste',
  };

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<SortMode>(
      icon: const Icon(Icons.sort),
      tooltip: 'Trier',
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final entry in _labels.entries)
          PopupMenuItem(
            value: entry.key,
            child: Row(
              children: [
                if (value == entry.key) const Icon(Icons.check, size: 18),
                const SizedBox(width: 8),
                Text(entry.value),
              ],
            ),
          ),
        const PopupMenuDivider(),
        const PopupMenuItem<SortMode>(
          enabled: false,
          child: Text(
            "Un appui lit toute la bibliothèque dans l'ordre choisi",
            style: TextStyle(fontSize: 12),
          ),
        ),
      ],
    );
  }
}
