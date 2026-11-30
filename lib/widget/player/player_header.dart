import 'package:audio_player/widget/common/player_icon_button.dart';
import 'package:audio_player/widget/player/artwork_scrim.dart';
import 'package:audio_player/widget/playback_options/playback_options_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

/// En-tête du lecteur : fermer · titre · options. Le titre porte l'action
/// d'accessibilité « Fermer le lecteur », équivalente au glissement.
class PlayerHeader extends StatelessWidget {
  static const closeLabel = 'Fermer le lecteur';

  final VoidCallback onClose;
  final VoidCallback onOpenOptions;

  const PlayerHeader({
    super.key,
    required this.onClose,
    required this.onOpenOptions,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: ArtworkScrim(
        child: Row(
          children: [
            PlayerIconButton(
              icon: Icons.keyboard_arrow_down,
              tooltip: closeLabel,
              size: 32,
              color: scheme.onSurface,
              onPressed: onClose,
            ),
            Expanded(
              child: Semantics(
                customSemanticsActions: {
                  const CustomSemanticsAction(label: closeLabel): onClose,
                },
                child: Text(
                  'En cours de lecture',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.titleMedium?.copyWith(color: scheme.onSurface),
                ),
              ),
            ),
            PlaybackOptionsButton(onPressed: onOpenOptions),
          ],
        ),
      ),
    );
  }
}
