import 'package:audio_player/utils/formatters.dart';
import 'package:audio_player/utils/song_list_view.dart';
import 'package:audio_player/widget/library/sort_menu_button.dart';
import 'package:flutter/material.dart';

class LibraryAppBar extends StatelessWidget implements PreferredSizeWidget {
  final int count;
  final bool isSearching;
  final TextEditingController searchController;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onToggleSearch;
  final bool favoritesOnly;
  final VoidCallback onToggleFavorites;
  final SortMode sortMode;
  final ValueChanged<SortMode> onSortSelected;

  const LibraryAppBar({
    super.key,
    required this.count,
    required this.isSearching,
    required this.searchController,
    required this.onQueryChanged,
    required this.onToggleSearch,
    required this.favoritesOnly,
    required this.onToggleFavorites,
    required this.sortMode,
    required this.onSortSelected,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      title: isSearching
          ? TextField(
              controller: searchController,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Rechercher...',
                border: InputBorder.none,
              ),
              onChanged: onQueryChanged,
            )
          : Text(
              count == 0
                  ? "Ma Playlist"
                  : pluralize(count, 'morceau', 'morceaux'),
            ),
      actions: [
        if (count > 0) ...[
          IconButton(
            icon: Icon(
              favoritesOnly ? Icons.favorite : Icons.favorite_border,
              color: favoritesOnly
                  ? Theme.of(context).colorScheme.primary
                  : null,
            ),
            tooltip: favoritesOnly ? "Tous les morceaux" : "Favoris uniquement",
            onPressed: onToggleFavorites,
          ),
          IconButton(
            icon: Icon(isSearching ? Icons.close : Icons.search),
            tooltip: isSearching ? "Fermer la recherche" : "Rechercher",
            onPressed: onToggleSearch,
          ),
          SortMenuButton(value: sortMode, onSelected: onSortSelected),
        ],
      ],
    );
  }
}
