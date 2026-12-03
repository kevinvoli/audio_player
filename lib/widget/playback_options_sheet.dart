import 'package:audio_player/learning/widgets/study_section.dart';
import 'package:audio_player/services/equalizer_service.dart';
import 'package:audio_player/widget/playback_options/ab_loop_section.dart';
import 'package:audio_player/widget/playback_options/equalizer_section.dart';
import 'package:audio_player/widget/playback_options/sleep_timer_section.dart';
import 'package:audio_player/widget/playback_options/speed_section.dart';
import 'package:flutter/material.dart';

/// Feuille « Options de lecture » : vitesse, minuterie, boucle A-B, égaliseur.
///
/// [context] doit se situer au-dessus de `ArtworkForeground` : la feuille
/// capture le thème de son contexte, et celui du lecteur altère les couleurs
/// de texte.
Future<void> showPlaybackOptionsSheet(
  BuildContext context, {
  EqualizerService? equalizer,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (_) => PlaybackOptionsSheet(equalizer: equalizer),
);

class PlaybackOptionsSheet extends StatelessWidget {
  final EqualizerService? equalizer;

  const PlaybackOptionsSheet({super.key, this.equalizer});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SpeedSection(),
          const SleepTimerSection(),
          const AbLoopSection(),
          const StudySection(),
          EqualizerSection(service: equalizer),
        ],
      ),
    );
  }
}
