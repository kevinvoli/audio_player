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

/// Index du morceau courant après le déplacement de [from] vers [to]
/// (positions finales, comme `ReorderableListView` après correction).
int indexAfterMove({
  required int currentIndex,
  required int from,
  required int to,
}) {
  if (currentIndex == from) return to;
  if (from < currentIndex && to >= currentIndex) return currentIndex - 1;
  if (from > currentIndex && to <= currentIndex) return currentIndex + 1;
  return currentIndex;
}

List<int> identityOrder(int length) => List<int>.generate(length, (i) => i);

/// Ordre aléatoire de [length] morceaux, le [first] en tête s'il est fourni
/// (comme `DefaultShuffleOrder.shuffle(initialIndex)`).
List<int> shuffledOrder(int length, {int? first, math.Random? random}) {
  final order = identityOrder(length)..shuffle(random);
  final at = first == null ? -1 : order.indexOf(first);
  if (at > 0) {
    final head = order[0];
    order[0] = order[at];
    order[at] = head;
  }
  return order;
}

/// Vrai si [order] contient chaque entier de `0` à [length] - 1 exactement une
/// fois.
bool isPermutationOf(List<int> order, int length) {
  if (order.length != length) return false;
  final seen = List<bool>.filled(length, false);
  for (final index in order) {
    if (index < 0 || index >= length || seen[index]) return false;
    seen[index] = true;
  }
  return true;
}

/// Ordre de lecture (positions vers index de file) après le retrait du morceau
/// [removedIndex] de la file.
List<int> orderAfterRemoval(List<int> order, int removedIndex) => [
  for (final index in order)
    if (index != removedIndex) index > removedIndex ? index - 1 : index,
];

/// Ordre de lecture après l'insertion d'un morceau à l'index de file
/// [insertedIndex], placé à la [position] de lecture (bornée à l'ordre).
List<int> orderAfterInsertion(
  List<int> order, {
  required int insertedIndex,
  required int position,
}) {
  final shifted = [
    for (final index in order) index >= insertedIndex ? index + 1 : index,
  ];
  shifted.insert(position.clamp(0, shifted.length), insertedIndex);
  return shifted;
}

/// Déplace l'entrée de [order] à la position [from] vers la position [to]
/// (position finale). Bornes invalides : copie inchangée.
List<int> moveInOrder(List<int> order, int from, int to) {
  final moved = List<int>.of(order);
  if (from < 0 || from >= moved.length || to < 0 || to >= moved.length) {
    return moved;
  }
  moved.insert(to, moved.removeAt(from));
  return moved;
}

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
