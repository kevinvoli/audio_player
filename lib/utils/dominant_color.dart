import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

const int _decodeSize = 64;

/// Couleur dominante d'une image encodée (PNG, JPEG, WebP...), ajustée pour
/// un fond sombre ; `null` si l'image ne peut pas être décodée ou n'a aucun
/// pixel opaque.
///
/// Le décodage réduit l'image à 64 px dans le moteur (seul l'appel part de
/// l'isolate principal), l'histogramme tourne dans un isolate de calcul.
Future<Color?> extractDominantColor(Uint8List bytes) async {
  ui.Codec? codec;
  ui.Image? image;
  try {
    codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: _decodeSize,
      targetHeight: _decodeSize,
    );
    image = (await codec.getNextFrame()).image;
    final rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (rgba == null) return null;
    final raw = rgba.buffer.asUint8List(rgba.offsetInBytes, rgba.lengthInBytes);
    final color = await compute(dominantColorFromRgba, raw);
    return color == null ? null : tuneForDarkBackground(color);
  } on Object {
    return null;
  } finally {
    image?.dispose();
    codec?.dispose();
  }
}

/// Moyenne des pixels du bucket de couleur le plus peuplé d'un buffer RGBA
/// (4 octets par pixel). Chaque canal est quantifié sur 3 bits (512 buckets) ;
/// les pixels dont l'alpha est inférieur à 128 sont ignorés, ainsi que les
/// pixels très sombres ou très clairs (fonds noirs et blancs), sauf si c'est
/// tout ce que contient l'image. `null` si aucun pixel n'est retenu.
Color? dominantColorFromRgba(Uint8List rgba) =>
    _dominant(rgba, skipExtremes: true) ??
    _dominant(rgba, skipExtremes: false);

const int _veryDark = 32;
const int _veryLight = 224;

Color? _dominant(Uint8List rgba, {required bool skipExtremes}) {
  const buckets = 1 << 9;
  final counts = List<int>.filled(buckets, 0);
  final sumR = List<int>.filled(buckets, 0);
  final sumG = List<int>.filled(buckets, 0);
  final sumB = List<int>.filled(buckets, 0);

  for (var i = 0; i + 3 < rgba.length; i += 4) {
    if (rgba[i + 3] < 128) continue;
    final r = rgba[i];
    final g = rgba[i + 1];
    final b = rgba[i + 2];
    if (skipExtremes) {
      final brightest = max(r, max(g, b));
      final darkest = min(r, min(g, b));
      if (brightest < _veryDark || darkest > _veryLight) continue;
    }
    final bucket = ((r >> 5) << 6) | ((g >> 5) << 3) | (b >> 5);
    counts[bucket]++;
    sumR[bucket] += r;
    sumG[bucket] += g;
    sumB[bucket] += b;
  }

  var best = -1;
  var bestCount = 0;
  for (var i = 0; i < buckets; i++) {
    if (counts[i] > bestCount) {
      bestCount = counts[i];
      best = i;
    }
  }
  if (best < 0) return null;
  return Color.fromARGB(
    255,
    (sumR[best] / bestCount).round(),
    (sumG[best] / bestCount).round(),
    (sumB[best] / bestCount).round(),
  );
}

/// Le dégradé du lecteur finit en noir sous du texte blanc : une couleur trop
/// claire est assombrie, une couleur teintée mais terne est resaturée. Les
/// gris (teinte indéfinie) ne sont pas colorés.
Color tuneForDarkBackground(Color color) {
  const maxLightness = 0.5;
  const minSaturation = 0.4;
  const grayThreshold = 0.08;
  final hsl = HSLColor.fromColor(color);
  final saturation = hsl.saturation > grayThreshold
      ? hsl.saturation.clamp(minSaturation, 1.0).toDouble()
      : hsl.saturation;
  return hsl
      .withSaturation(saturation)
      .withLightness(hsl.lightness.clamp(0.0, maxLightness).toDouble())
      .toColor();
}
