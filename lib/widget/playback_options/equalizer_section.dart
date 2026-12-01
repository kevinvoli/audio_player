import 'dart:async';

import 'package:audio_player/pages/equalizer_page.dart';
import 'package:audio_player/services/equalizer_service.dart';
import 'package:audio_player/widget/playback_options/options_section.dart';
import 'package:flutter/material.dart';

/// Absente hors Android : l'égaliseur n'y existe pas.
class EqualizerSection extends StatelessWidget {
  /// Service utilisé ; l'instance de l'application par défaut.
  final EqualizerService? service;

  const EqualizerSection({super.key, this.service});

  @override
  Widget build(BuildContext context) {
    if (!(service ?? EqualizerService.instance).isAndroid) {
      return const SizedBox.shrink();
    }
    return OptionsSection(
      title: 'Égaliseur',
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.equalizer),
        title: const Text("Ouvrir l'égaliseur"),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          final navigator = Navigator.of(context);
          navigator.pop();
          unawaited(
            navigator.push(
              MaterialPageRoute<void>(
                builder: (_) => EqualizerPage(service: service),
              ),
            ),
          );
        },
      ),
    );
  }
}
