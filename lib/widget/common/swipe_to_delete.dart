import 'package:flutter/material.dart';

class SwipeToDelete extends StatelessWidget {
  final String itemKey;
  final Widget child;
  final VoidCallback onDismissed;

  /// Durée du rétrécissement de la ligne après le balayage ; `null` la retire
  /// aussitôt, ce qui exige que [onDismissed] la supprime de la liste de
  /// façon synchrone (liste à hauteur de ligne fixe).
  final Duration? resizeDuration;

  /// Refuse le balayage en renvoyant `false` : la ligne revient en place.
  final Future<bool> Function()? confirmDismiss;

  static const Duration defaultResizeDuration = Duration(milliseconds: 300);

  /// Part de la largeur à franchir pour retirer la ligne (0,4 par défaut dans
  /// Flutter : trop loin pour un glissement lent au pouce).
  static const double dismissThreshold = 0.25;

  const SwipeToDelete({
    super.key,
    required this.itemKey,
    required this.child,
    required this.onDismissed,
    this.resizeDuration = defaultResizeDuration,
    this.confirmDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Dismissible(
      key: ValueKey(itemKey),
      direction: DismissDirection.endToStart,
      dismissThresholds: const {DismissDirection.endToStart: dismissThreshold},
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: scheme.error,
        child: Icon(Icons.delete, color: scheme.onError),
      ),
      resizeDuration: resizeDuration,
      confirmDismiss: confirmDismiss == null ? null : (_) => confirmDismiss!(),
      onDismissed: (_) => onDismissed(),
      child: child,
    );
  }
}
