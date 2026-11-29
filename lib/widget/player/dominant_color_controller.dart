import 'dart:typed_data';

import 'package:audio_player/model/song.dart';
import 'package:flutter/material.dart';
import 'package:palette_generator/palette_generator.dart';

/// Couleur dominante de la jaquette du morceau courant.
class DominantColorController extends ValueNotifier<Color> {
  static const Color fallback = Colors.deepPurple;

  DominantColorController() : super(fallback);

  int _generation = 0;
  bool _disposed = false;

  Future<void> updateFor(Song? song) async {
    final generation = ++_generation;
    final bytes = song?.picture?.bytes;
    final color = bytes == null || bytes.length < 4
        ? fallback
        : await _extract(bytes);
    if (_disposed || generation != _generation) return;
    value = color;
  }

  Future<Color> _extract(Uint8List bytes) async {
    try {
      final palette = await PaletteGenerator.fromImageProvider(
        MemoryImage(bytes),
        maximumColorCount: 8,
      );
      return palette.dominantColor?.color ??
          palette.vibrantColor?.color ??
          fallback;
    } on Object {
      return fallback;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
