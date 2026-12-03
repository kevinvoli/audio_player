import 'dart:convert';

import 'package:audio_player/learning/models/segment.dart';
import 'package:audio_player/learning/services/segment_builder.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Duration maxSegmentOffset = Duration(milliseconds: 500);
const Duration segmentOffsetStep = Duration(milliseconds: 50);

const _offsetsKey = 'learning_segment_offsets';

/// Ramène [value] dans [-maxSegmentOffset, maxSegmentOffset].
Duration clampSegmentOffset(Duration value) => Duration(
  milliseconds: value.inMilliseconds.clamp(
    -maxSegmentOffset.inMilliseconds,
    maxSegmentOffset.inMilliseconds,
  ),
);

/// Décale chaque segment de [offset] (positif : plus tard), borné à
/// [0, [total]]. Les segments devenus vides sont retirés et les index
/// renumérotés. La fin du dernier segment est plafonnée à
/// [SegmentBuilder.maxDuration] après son début : sans cela il englobe
/// l'outro jusqu'à la fin du morceau.
List<Segment> applySegmentOffset(
  List<Segment> segments,
  Duration offset, {
  Duration? total,
}) {
  final limit = total != null && total > Duration.zero ? total : null;
  Duration bounded(Duration value) {
    if (value < Duration.zero) return Duration.zero;
    if (limit != null && value > limit) return limit;
    return value;
  }

  final result = <Segment>[];
  for (var i = 0; i < segments.length; i++) {
    final segment = segments[i];
    final start = bounded(segment.start + offset);
    var end = bounded(segment.end + offset);
    if (i == segments.length - 1) {
      final cap = start + SegmentBuilder.maxDuration;
      if (end > cap) end = cap;
    }
    if (end <= start) continue;
    result.add(
      Segment(
        index: result.length,
        start: start,
        end: end,
        text: segment.text,
        translation: segment.translation,
        source: segment.source,
      ),
    );
  }
  return result;
}

/// Décalage des horodatages par morceau, dans une seule clé JSON
/// (chemin -> millisecondes). Une entrée à zéro est supprimée.
class SegmentOffsetStore {
  const SegmentOffsetStore._();

  static Future<Duration> read(String songPath) async {
    final prefs = await SharedPreferences.getInstance();
    final millis = _decode(prefs.getString(_offsetsKey))[songPath] ?? 0;
    return clampSegmentOffset(Duration(milliseconds: millis));
  }

  static Future<void> write(String songPath, Duration offset) async {
    final prefs = await SharedPreferences.getInstance();
    final offsets = _decode(prefs.getString(_offsetsKey));
    final value = clampSegmentOffset(offset);
    if (value == Duration.zero) {
      offsets.remove(songPath);
    } else {
      offsets[songPath] = value.inMilliseconds;
    }
    if (offsets.isEmpty) {
      await prefs.remove(_offsetsKey);
    } else {
      await prefs.setString(_offsetsKey, jsonEncode(offsets));
    }
  }

  static Map<String, int> _decode(String? raw) {
    if (raw == null) return {};
    try {
      final Object? json = jsonDecode(raw);
      if (json is! Map<String, Object?>) return {};
      return {
        for (final entry in json.entries)
          if (entry.value case final int millis) entry.key: millis,
      };
    } on FormatException catch (e) {
      debugPrint('Décalages des paroles illisibles : $e');
      return {};
    }
  }
}
