import 'package:flutter/material.dart';

/// Bouton « Paroles » : alternative explicite au tap sur la jaquette.
class LyricsToggleButton extends StatelessWidget {
  final bool showing;
  final VoidCallback onPressed;

  const LyricsToggleButton({
    super.key,
    required this.showing,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: Semantics(
        toggled: showing,
        child: TextButton.icon(
          onPressed: onPressed,
          icon: const Icon(Icons.lyrics_outlined),
          label: const Text('Paroles'),
          style: TextButton.styleFrom(
            foregroundColor: scheme.onSurface,
            backgroundColor: showing
                ? scheme.primary.withValues(alpha: 0.2)
                : null,
          ),
        ),
      ),
    );
  }
}
