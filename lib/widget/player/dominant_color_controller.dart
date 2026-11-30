import 'dart:async';
import 'dart:typed_data';

import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/artwork_cache.dart';
import 'package:audio_player/utils/dominant_color.dart';
import 'package:flutter/material.dart';

typedef ArtworkBytesLoader = Future<Uint8List?> Function(String path);
typedef DominantColorExtractor = Future<Color?> Function(Uint8List bytes);

/// Couleur dominante de la jaquette du morceau courant.
///
/// Chaque demande reçoit un numéro de génération : le résultat d'une demande
/// qui n'est plus la dernière est ignoré, même pour un chemin identique.
class DominantColorController extends ValueNotifier<Color> {
  static const Color fallback = Colors.deepPurple;
  static const Duration defaultTimeout = Duration(seconds: 2);

  final ArtworkBytesLoader _loadBytes;
  final DominantColorExtractor _extract;
  final Duration _timeout;

  DominantColorController({
    ArtworkBytesLoader loadBytes = bytesFor,
    DominantColorExtractor extract = extractDominantColor,
    Duration timeout = defaultTimeout,
  }) : _loadBytes = loadBytes,
       _extract = extract,
       _timeout = timeout,
       super(fallback);

  int _generation = 0;
  bool _disposed = false;

  Future<void> updateFor(Song? song) async {
    final generation = ++_generation;
    final path = song?.path;
    final color = path == null ? null : await _resolve(path);
    if (_disposed || generation != _generation) return;
    value = color ?? fallback;
  }

  // Au-delà du délai, le fallback s'applique : garder la couleur du morceau
  // précédent afficherait celle d'une autre pochette. Le résultat tardif est
  // alors ignoré.
  Future<Color?> _resolve(String path) async {
    try {
      return await _compute(path).timeout(_timeout);
    } on Object {
      return null;
    }
  }

  Future<Color?> _compute(String path) async {
    final bytes = await _loadBytes(path);
    if (bytes == null || bytes.length < 4) return null;
    return _extract(bytes);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
