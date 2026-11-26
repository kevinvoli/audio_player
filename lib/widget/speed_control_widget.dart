import 'package:audio_player/services/audio_service.dart';
import 'package:flutter/material.dart';

const _speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

String _speedLabel(double speed) => '${speed}x';

class SpeedControlWidget extends StatelessWidget {
  const SpeedControlWidget({super.key});

  void _showSpeedSheet(BuildContext context, double currentSpeed) {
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
                "Vitesse de lecture",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ..._speeds.map((speed) {
                final isSelected = (speed - currentSpeed).abs() < 0.01;
                return ListTile(
                  title: Text(
                    speed == 1.0 ? "Normal (1x)" : _speedLabel(speed),
                    style: TextStyle(
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                      color: isSelected
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ),
                  ),
                  trailing: isSelected
                      ? Icon(
                          Icons.check,
                          color: Theme.of(context).colorScheme.primary,
                        )
                      : null,
                  onTap: () {
                    AudioService().player.setSpeed(speed);
                    Navigator.pop(context);
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final player = AudioService().player;

    return StreamBuilder<double>(
      stream: player.speedStream,
      builder: (context, snapshot) {
        final speed = snapshot.data ?? 1.0;
        final label = speed == 1.0 ? "1x" : _speedLabel(speed);

        return TextButton.icon(
          onPressed: () => _showSpeedSheet(context, speed),
          icon: const Icon(Icons.speed, size: 18, color: Colors.white70),
          label: Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
        );
      },
    );
  }
}
