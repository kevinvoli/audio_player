import 'dart:async';
import 'dart:math' as math;
import 'package:audio_player/services/audio_service.dart';
import 'package:audio_player/services/sleep_timer_controller.dart';
import 'package:flutter/material.dart';

class SleepTimerWidget extends StatefulWidget {
  const SleepTimerWidget({super.key});

  @override
  State<SleepTimerWidget> createState() => _SleepTimerWidgetState();
}

class _SleepTimerWidgetState extends State<SleepTimerWidget> {
  final SleepTimerController _controller = AudioService().sleepTimer;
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
                  leading: const Icon(Icons.cancel_outlined, color: Colors.red),
                  title: const Text(
                    "Annuler la minuterie",
                    style: TextStyle(color: Colors.red),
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

  String _fmt(Duration remaining) {
    final total = math.max(0, (remaining.inMilliseconds / 1000).ceil());
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DateTime?>(
      valueListenable: _controller.deadline,
      builder: (context, deadline, _) {
        final remaining = deadline?.difference(DateTime.now());
        final active = remaining != null;
        final color = active ? Colors.amberAccent : Colors.white54;
        return TextButton.icon(
          onPressed: _showSheet,
          icon: Icon(Icons.bedtime, size: 18, color: color),
          label: Text(
            active ? _fmt(remaining) : "Veille",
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
