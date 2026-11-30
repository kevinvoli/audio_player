import 'package:flutter/material.dart';

class PlayerIconButton extends StatelessWidget {
  static const _minTarget = BoxConstraints(
    minWidth: kMinInteractiveDimension,
    minHeight: kMinInteractiveDimension,
  );

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;
  final Color? color;
  final bool compact;

  /// État d'un bouton à bascule, annoncé par les lecteurs d'écran.
  final bool? toggled;

  /// État textuel annoncé après le nom (« tout », « désactivée »…).
  final String? semanticValue;

  const PlayerIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onPressed,
    this.size = 40,
    this.color,
    this.compact = false,
    this.toggled,
    this.semanticValue,
  });

  @override
  Widget build(BuildContext context) {
    final button = IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon),
      iconSize: size,
      color: color,
      padding: compact ? EdgeInsets.zero : const EdgeInsets.all(8),
      constraints: _minTarget,
    );
    if (toggled == null && semanticValue == null) return button;
    // Sans fusion, l'état se poserait sur un nœud voisin du bouton.
    return MergeSemantics(
      child: Semantics(toggled: toggled, value: semanticValue, child: button),
    );
  }
}
