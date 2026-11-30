import 'package:flutter/material.dart';

/// Section de la feuille d'options : un titre (annoncé comme en-tête) et son
/// contenu.
class OptionsSection extends StatelessWidget {
  final String title;
  final Widget child;

  const OptionsSection({super.key, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}
