import 'package:flutter/material.dart';

/// Bouton « ⋮ » ouvrant un menu, avec une cible tactile de 48 dp.
class MenuIconButton<T> extends StatelessWidget {
  final String tooltip;
  final PopupMenuItemBuilder<T> itemBuilder;
  final PopupMenuItemSelected<T> onSelected;
  final IconData icon;
  final bool enabled;

  const MenuIconButton({
    super.key,
    required this.tooltip,
    required this.itemBuilder,
    required this.onSelected,
    this.icon = Icons.more_vert,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      icon: Icon(icon),
      tooltip: tooltip,
      enabled: enabled,
      style: IconButton.styleFrom(
        minimumSize: const Size.square(kMinInteractiveDimension),
      ),
      onSelected: onSelected,
      itemBuilder: itemBuilder,
    );
  }
}

/// Option d'un menu à choix unique : la coche est annoncée aux lecteurs
/// d'écran et réserve sa largeur pour aligner les libellés.
class CheckedMenuItem<T> extends PopupMenuItem<T> {
  static const _checkSize = 18.0;

  CheckedMenuItem({
    super.key,
    required T super.value,
    required String label,
    required bool checked,
  }) : super(
         child: Semantics(
           checked: checked,
           inMutuallyExclusiveGroup: true,
           child: Row(
             children: [
               ExcludeSemantics(
                 child: SizedBox(
                   width: _checkSize,
                   child: checked
                       ? const Icon(Icons.check, size: _checkSize)
                       : null,
                 ),
               ),
               const SizedBox(width: 8),
               Flexible(child: Text(label)),
             ],
           ),
         ),
       );
}
