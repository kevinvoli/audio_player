import 'package:audio_player/model/song.dart';
import 'package:flutter/material.dart';

class TrackInfo extends StatelessWidget {
  final Song song;

  const TrackInfo({super.key, required this.song});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(
          song.displayTitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          song.artist ?? 'Artiste inconnu',
          style: TextStyle(fontSize: 15, color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
