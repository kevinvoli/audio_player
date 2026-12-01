import 'package:audio_player/widget/common/theme_menu_button.dart';
import 'package:flutter/material.dart';

class LearnPage extends StatelessWidget {
  const LearnPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: const Text('Apprendre'),
        actions: const [ThemeMenuButton()],
      ),
    );
  }
}
