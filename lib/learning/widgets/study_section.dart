import 'dart:async';

import 'package:audio_player/learning/learning_services.dart';
import 'package:audio_player/learning/learning_settings.dart';
import 'package:audio_player/learning/pages/study_page.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/widget/playback_options/options_section.dart';
import 'package:flutter/material.dart';

/// Section « Apprentissage » de la feuille d'options : absente tant que le
/// mode apprentissage est désactivé ou que le morceau n'a pas de paroles.
class StudySection extends StatelessWidget {
  const StudySection({super.key});

  static bool _hasLyrics(Song? song) =>
      song?.lyrics?.any((line) => line.text.trim().isNotEmpty) ?? false;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: learningEnabled,
      builder: (context, enabled, _) {
        if (!enabled) return const SizedBox.shrink();
        final bridge = LearningServices().playerBridge;
        return StreamBuilder<Song?>(
          stream: bridge.currentSongStream,
          initialData: bridge.currentSong,
          builder: (context, snapshot) {
            if (!_hasLyrics(snapshot.data)) return const SizedBox.shrink();
            return OptionsSection(
              title: 'Apprentissage',
              child: Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonalIcon(
                  icon: const Icon(Icons.school_outlined),
                  label: const Text('Étudier phrase par phrase'),
                  onPressed: () => _open(context),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _open(BuildContext context) {
    final navigator = Navigator.of(context);
    navigator.pop();
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => const StudyPage()),
      ),
    );
  }
}
