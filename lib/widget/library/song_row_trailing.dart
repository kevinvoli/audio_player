import 'package:audio_player/learning/learning_settings.dart';
import 'package:audio_player/widget/common/favorite_icon_button.dart';
import 'package:audio_player/widget/common/menu_icon_button.dart';
import 'package:audio_player/widget/common/queue_actions.dart';
import 'package:audio_player/widget/pulsing_bars_widget.dart';
import 'package:flutter/material.dart';

enum _RowAction {
  playNext,
  addToQueue,
  addToPlaylist,
  toggleFavorite,
  learningProfile,
  remove,
}

class SongRowTrailing extends StatelessWidget {
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final bool isCurrent;
  final bool isPlaying;

  /// Le menu « ⋮ » n'apparaît que si l'une de ces actions est fournie : c'est
  /// l'alternative accessible au glissement et à l'appui long.
  final VoidCallback? onPlayNext;
  final VoidCallback? onAddToQueue;
  final VoidCallback? onAddToPlaylist;
  final VoidCallback? onRemove;

  /// Entrée « Profil d'apprentissage… », affichée seulement si le mode
  /// apprentissage est actif à l'ouverture du menu.
  final VoidCallback? onLearningProfile;

  /// Titre du morceau, pour nommer le menu (« Options de » suivi du titre).
  final String? songTitle;

  const SongRowTrailing({
    super.key,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.isCurrent,
    required this.isPlaying,
    this.onPlayNext,
    this.onAddToQueue,
    this.onAddToPlaylist,
    this.onRemove,
    this.onLearningProfile,
    this.songTitle,
  });

  bool get _hasMenu =>
      onPlayNext != null ||
      onAddToQueue != null ||
      onAddToPlaylist != null ||
      onRemove != null;

  void _onSelected(_RowAction action) => switch (action) {
    _RowAction.playNext => onPlayNext?.call(),
    _RowAction.addToQueue => onAddToQueue?.call(),
    _RowAction.addToPlaylist => onAddToPlaylist?.call(),
    _RowAction.toggleFavorite => onToggleFavorite(),
    _RowAction.learningProfile => onLearningProfile?.call(),
    _RowAction.remove => onRemove?.call(),
  };

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FavoriteIconButton(
          isFavorite: isFavorite,
          onPressed: onToggleFavorite,
          compact: true,
        ),
        if (_hasMenu)
          MenuIconButton<_RowAction>(
            tooltip: songTitle == null
                ? 'Options du morceau'
                : 'Options de « $songTitle »',
            onSelected: _onSelected,
            itemBuilder: (_) => [
              if (onPlayNext != null)
                PopupMenuItem(
                  value: _RowAction.playNext,
                  child: Text(QueueAction.playNext.label),
                ),
              if (onAddToQueue != null)
                PopupMenuItem(
                  value: _RowAction.addToQueue,
                  child: Text(QueueAction.addToQueue.label),
                ),
              if (onAddToPlaylist != null)
                const PopupMenuItem(
                  value: _RowAction.addToPlaylist,
                  child: Text('Ajouter à une playlist'),
                ),
              PopupMenuItem(
                value: _RowAction.toggleFavorite,
                child: Text(
                  isFavorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
                ),
              ),
              if (onLearningProfile != null && learningEnabled.value)
                const PopupMenuItem(
                  value: _RowAction.learningProfile,
                  child: Text("Profil d'apprentissage…"),
                ),
              if (onRemove != null)
                const PopupMenuItem(
                  value: _RowAction.remove,
                  child: Text('Retirer'),
                ),
            ],
          ),
        ExcludeSemantics(
          child: SizedBox(
            width: 36,
            height: 36,
            child: isCurrent && isPlaying
                ? Center(child: PulsingBarsWidget(color: primary, size: 28))
                : Icon(
                    isCurrent ? Icons.play_circle : Icons.play_arrow_rounded,
                    size: 36,
                    color: isCurrent ? primary : null,
                  ),
          ),
        ),
      ],
    );
  }
}
