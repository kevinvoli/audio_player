import 'dart:async';
import 'package:audio_player/services/audio_service.dart';
import 'package:flutter/material.dart';

class SleepTimerWidget extends StatefulWidget {
  const SleepTimerWidget({super.key});

  @override
  State<SleepTimerWidget> createState() => _SleepTimerWidgetState();
}

class _SleepTimerWidgetState extends State<SleepTimerWidget> {
  Timer? _timer;
  Duration? _remaining;

  static const _options = [15, 30, 45, 60];

  void _start(int minutes) {
    _timer?.cancel();
    setState(() => _remaining = Duration(minutes: minutes));

    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      setState(() {
        _remaining = _remaining! - const Duration(seconds: 1);
        if (_remaining!.inSeconds <= 0) {
          t.cancel();
          _remaining = null;
          AudioService().player.pause();
        }
      });
    });
  }

  void _cancel() {
    _timer?.cancel();
    setState(() => _remaining = null);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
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
              ..._options.map((min) => ListTile(
                leading: const Icon(Icons.bedtime_outlined),
                title: Text("$min minutes"),
                onTap: () { Navigator.pop(context); _start(min); },
              )),
              if (_remaining != null)
                ListTile(
                  leading: const Icon(Icons.cancel_outlined, color: Colors.red),
                  title: const Text("Annuler la minuterie", style: TextStyle(color: Colors.red)),
                  onTap: () { Navigator.pop(context); _cancel(); },
                ),
            ],
          ),
        );
      },
    );
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: _showSheet,
      icon: Icon(
        Icons.bedtime,
        size: 18,
        color: _remaining != null ? Colors.amberAccent : Colors.white54,
      ),
      label: Text(
        _remaining != null ? _fmt(_remaining!) : "Veille",
        style: TextStyle(
          color: _remaining != null ? Colors.amberAccent : Colors.white54,
          fontSize: 13,
        ),
      ),
      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
    );
  }
}
