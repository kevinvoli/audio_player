import 'dart:async';
import 'package:audio_player/services/player_service.dart';
import 'package:audio_player/services/sleep_timer_controller.dart';
import 'package:audio_player/theme/app_theme.dart';
import 'package:audio_player/utils/formatters.dart';
import 'package:flutter/material.dart';

class SleepTimerWidget extends StatefulWidget {
  const SleepTimerWidget({super.key});

  @override
  State<SleepTimerWidget> createState() => _SleepTimerWidgetState();
}

class _SleepTimerWidgetState extends State<SleepTimerWidget> {
  final SleepTimerController _controller = PlayerService().sleepTimer;
  Timer? _ticker;

  static const _options = [15, 30, 45, 60];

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

  void _showSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                "Minuterie de mise en veille",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ..._options.map(
                (min) => ListTile(
                  leading: const Icon(Icons.bedtime_outlined),
                  title: Text("$min minutes"),
                  onTap: () {
                    Navigator.pop(context);
                    _controller.start(Duration(minutes: min));
                  },
                ),
              ),
              if (_controller.deadline.value != null)
                ListTile(
                  leading: Icon(
                    Icons.cancel_outlined,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(
                    "Annuler la minuterie",
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    _controller.cancel();
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DateTime?>(
      valueListenable: _controller.deadline,
      builder: (context, deadline, _) {
        final remaining = deadline?.difference(DateTime.now());
        final active = remaining != null;
        final color = active
            ? PlayerColors.of(context).timerActive
            : Theme.of(context).colorScheme.onSurfaceVariant;
        return TextButton.icon(
          onPressed: _showSheet,
          icon: Icon(Icons.bedtime, size: 18, color: color),
          label: Text(
            active
                ? formatDuration(
                    Duration(seconds: (remaining.inMilliseconds / 1000).ceil()),
                  )
                : "Veille",
            style: TextStyle(color: color, fontSize: 13),
          ),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
        );
      },
    );
  }
}
