import 'package:audio_player/model/song.dart';
import 'package:flutter/material.dart';

class TrackInfo extends StatelessWidget {
  final Song song;

  const TrackInfo({super.key, required this.song});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          song.title ?? 'Titre inconnu',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          song.artist ?? 'Artiste inconnu',
          style: TextStyle(
            fontSize: 15,
            color: Colors.white.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }
}
