import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/favorites_service.dart';
import 'package:audio_player/widget/common/favorite_icon_button.dart';
import 'package:flutter/material.dart';

class FavoriteButton extends StatelessWidget {
  final Song song;

  const FavoriteButton({super.key, required this.song});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Set<String>>(
      valueListenable: FavoritesService.favorites,
      builder: (context, favorites, _) => FavoriteIconButton(
        isFavorite: favorites.contains(song.path),
        onPressed: () => FavoritesService.toggle(song.path),
      ),
    );
  }
}
