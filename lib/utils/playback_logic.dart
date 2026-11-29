import 'dart:async';
import 'dart:math' as math;

import 'package:audio_player/model/ab_loop.dart';

({double value, double max}) sliderBounds(
  Duration position,
  Duration? duration,
) {
  final max = math.max(duration?.inMilliseconds ?? 0, 1).toDouble();
  final value = position.inMilliseconds.toDouble().clamp(0.0, max);
  return (value: value, max: max);
}

int resolveRestoreIndex({
  required List<String> restoredPaths,
  String? savedPath,
  int savedIndex = 0,
}) {
  if (restoredPaths.isEmpty) return 0;
  final byPath = savedPath == null ? -1 : restoredPaths.indexOf(savedPath);
  if (byPath >= 0) return byPath;
  return savedIndex.clamp(0, restoredPaths.length - 1);
}

bool shouldLoopBack(Duration position, AbLoop? loop) {
  final end = loop?.end;
  return end != null && position >= end;
}

const restartThreshold = Duration(seconds: 3);

/// « Précédent » revient au début de la piste au-delà du seuil (strictement),
/// ou quand il n'y a pas de piste précédente ; sinon il change de morceau.
bool shouldRestartTrack(Duration position, {required bool hasPrevious}) =>
    !hasPrevious || position > restartThreshold;

int indexAfterRemoval({required int currentIndex, required int removedIndex}) =>
    removedIndex < currentIndex ? currentIndex - 1 : currentIndex;

int indexAfterInsertion({
  required int currentIndex,
  required int insertedIndex,
}) => insertedIndex <= currentIndex ? currentIndex + 1 : currentIndex;

/// Ignore toute émission dont la séquence diffère de celle de l'émission
/// précédente (la 1re émission passe toujours). Un remove/insert just_audio
/// diffuse d'abord la nouvelle séquence avec l'ancien index, puis l'évènement
/// plateforme corrige l'index : seule l'émission suivante, stable, est propagée.
Stream<T> skipSequenceTransitions<S, T>(
  Stream<S> states, {
  required Object? Function(S) sequenceOf,
  required T Function(S) select,
}) async* {
  var first = true;
  Object? previous;
  await for (final state in states) {
    final sequence = sequenceOf(state);
    final stable = first || identical(previous, sequence);
    first = false;
    previous = sequence;
    if (stable) yield select(state);
  }
}
