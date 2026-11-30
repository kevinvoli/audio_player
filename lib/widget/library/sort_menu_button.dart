import 'package:audio_player/utils/song_list_view.dart';
import 'package:audio_player/widget/common/menu_icon_button.dart';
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
    SortMode.byAlbum: 'Par album',
  };

  @override
  Widget build(BuildContext context) {
    return MenuIconButton<SortMode>(
      icon: Icons.sort,
      tooltip: 'Trier',
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final entry in _labels.entries)
          CheckedMenuItem<SortMode>(
            value: entry.key,
            label: entry.value,
            checked: value == entry.key,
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
