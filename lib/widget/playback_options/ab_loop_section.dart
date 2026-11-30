import 'package:audio_player/model/ab_loop.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/theme/app_theme.dart';
import 'package:audio_player/utils/formatters.dart';
import 'package:audio_player/widget/playback_options/options_section.dart';
import 'package:flutter/material.dart';

/// Les boutons lisent la position au moment de l'appui : aucun abonnement.
class AbLoopSection extends StatelessWidget {
  const AbLoopSection({super.key});

  @override
  Widget build(BuildContext context) {
    final service = PlayerService();
    final abLoop = service.abLoop;
    final colors = PlayerColors.of(context);

    return OptionsSection(
      title: 'Boucle A-B',
      child: ValueListenableBuilder<AbLoop?>(
        valueListenable: abLoop.loop,
        builder: (context, loop, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(formatAbLoop(loop)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => abLoop.setStart(service.player.position),
                  icon: Icon(
                    Icons.playlist_add_check_circle,
                    color: colors.loopStart,
                  ),
                  label: const Text('Point A'),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => abLoop.setEnd(service.player.position),
                  icon: Icon(Icons.playlist_add_circle, color: colors.loopEnd),
                  label: const Text('Point B'),
                ),
                TextButton.icon(
                  onPressed: loop == null ? null : abLoop.clear,
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Effacer la boucle'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
