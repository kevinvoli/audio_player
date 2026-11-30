import 'package:flutter/material.dart';

class SwipeToDelete extends StatelessWidget {
  final String itemKey;
  final Widget child;
  final VoidCallback onDismissed;

  /// Durée du rétrécissement de la ligne après le balayage ; `null` la retire
  /// aussitôt, ce qui exige que [onDismissed] la supprime de la liste de
  /// façon synchrone (liste à hauteur de ligne fixe).
  final Duration? resizeDuration;

  static const Duration defaultResizeDuration = Duration(milliseconds: 300);

  const SwipeToDelete({
    super.key,
    required this.itemKey,
    required this.child,
    required this.onDismissed,
    this.resizeDuration = defaultResizeDuration,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Dismissible(
      key: ValueKey(itemKey),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: scheme.error,
        child: Icon(Icons.delete, color: scheme.onError),
      ),
      resizeDuration: resizeDuration,
      onDismissed: (_) => onDismissed(),
      child: child,
    );
  }
}
