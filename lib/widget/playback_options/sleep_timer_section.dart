import 'dart:async';

import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/services/sleep_timer_controller.dart';
import 'package:audio_player/theme/app_theme.dart';
import 'package:audio_player/utils/formatters.dart';
import 'package:audio_player/widget/playback_options/options_section.dart';
import 'package:flutter/material.dart';

const sleepTimerMinutes = [15, 30, 45, 60];

class SleepTimerSection extends StatefulWidget {
  const SleepTimerSection({super.key});

  @override
  State<SleepTimerSection> createState() => _SleepTimerSectionState();
}

class _SleepTimerSectionState extends State<SleepTimerSection> {
  final SleepTimerController _controller = PlayerService().sleepTimer;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _controller.deadline.addListener(_syncTicker);
    _syncTicker();
  }

  @override
  void dispose() {
    _controller.deadline.removeListener(_syncTicker);
    _ticker?.cancel();
    super.dispose();
  }

  void _syncTicker() {
    if (_controller.deadline.value == null) {
      _ticker?.cancel();
      _ticker = null;
    } else {
      _ticker ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return OptionsSection(
      title: 'Minuterie de mise en veille',
      child: ValueListenableBuilder<DateTime?>(
        valueListenable: _controller.deadline,
        builder: (context, deadline, _) {
          final remaining = deadline?.difference(DateTime.now());
          final remainingLabel = remaining == null
              ? null
              : formatDuration(
                  Duration(seconds: (remaining.inMilliseconds / 1000).ceil()),
                );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (remainingLabel != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      ExcludeSemantics(
                        child: Icon(
                          Icons.bedtime,
                          size: 20,
                          color: PlayerColors.of(context).timerActive,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Temps restant : $remainingLabel',
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Wrap(
                spacing: 8,
                children: [
                  for (final minutes in sleepTimerMinutes)
                    ActionChip(
                      label: Text('$minutes min'),
                      onPressed: () =>
                          _controller.start(Duration(minutes: minutes)),
                    ),
                ],
              ),
              if (remaining != null)
                TextButton.icon(
                  onPressed: _controller.cancel,
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Annuler la minuterie'),
                  style: TextButton.styleFrom(foregroundColor: scheme.error),
                ),
            ],
          );
        },
      ),
    );
  }
}
