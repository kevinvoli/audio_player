import 'package:audio_player/model/song.dart';
import 'package:flutter/material.dart';

class ArtworkThumbnail extends StatelessWidget {
  final Song? song;
  final double size;
  final double radius;

  const ArtworkThumbnail({
    super.key,
    this.song,
    this.size = 48,
    this.radius = 4,
  });

  @override
  Widget build(BuildContext context) {
    final picture = song?.picture;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: picture == null
          ? _placeholder(context)
          : Image.memory(
              picture.bytes,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _placeholder(context),
            ),
    );
  }

  Widget _placeholder(BuildContext context) => Container(
    width: size,
    height: size,
    color: Theme.of(context).colorScheme.primaryContainer,
    child: Icon(Icons.music_note, size: size * 0.5),
  );
}
