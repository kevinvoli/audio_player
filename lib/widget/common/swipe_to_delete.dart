import 'package:flutter/material.dart';

class SwipeToDelete extends StatelessWidget {
  final String itemKey;
  final Widget child;
  final VoidCallback onDismissed;

  const SwipeToDelete({
    super.key,
    required this.itemKey,
    required this.child,
    required this.onDismissed,
  });

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey(itemKey),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Colors.red.shade400,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) => onDismissed(),
      child: child,
    );
  }
}
