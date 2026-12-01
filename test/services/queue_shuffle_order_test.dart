import 'dart:math';

import 'package:audio_player/services/queue_shuffle_order.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late QueueShuffleOrder order;

  setUp(() {
    order = QueueShuffleOrder(random: Random(7))..insert(0, 6);
  });

  List<int> sorted(List<int> indices) => List<int>.of(indices)..sort();

  // Ce que fait just_audio pour `moveAudioSource(i, i)`.
  void moveInPlace(int i) => order
    ..removeRange(i, i + 1)
    ..insert(i, 1);

  test('sans demande : insert aléatoire, ordre complet', () {
    expect(sorted(order.indices), [0, 1, 2, 3, 4, 5]);

    order.insert(6, 1);

    expect(sorted(order.indices), [0, 1, 2, 3, 4, 5, 6]);
  });

  test('chargement initial sans demande : mélange aléatoire', () {
    final fresh = QueueShuffleOrder(random: Random(3))
      ..clear()
      ..insert(0, 8);

    expect(sorted(fresh.indices), [0, 1, 2, 3, 4, 5, 6, 7]);
    expect(fresh.indices, isNot([0, 1, 2, 3, 4, 5, 6, 7]));
  });

  test('demande valide : appliquée à la prochaine insertion', () {
    order.request([5, 3, 1, 0, 2, 4]);

    moveInPlace(2);

    expect(order.indices, [5, 3, 1, 0, 2, 4]);
  });

  test(
    'insertion d\'un nouvel index : la demande porte la nouvelle taille',
    () {
      order.request([6, 0, 3, 1, 5, 2, 4]);

      order.insert(6, 1);

      expect(order.indices, [6, 0, 3, 1, 5, 2, 4]);
    },
  );

  test('demande consommée une seule fois', () {
    order.request([5, 4, 3, 2, 1, 0]);
    moveInPlace(0);

    final applied = List<int>.of(order.indices);
    moveInPlace(3);

    expect(applied, [5, 4, 3, 2, 1, 0]);
    expect(sorted(order.indices), [0, 1, 2, 3, 4, 5]);
  });

  test('demande de mauvaise taille : insertion aléatoire, demande oubliée', () {
    order.request([1, 0]);

    order.insert(6, 1);

    expect(sorted(order.indices), [0, 1, 2, 3, 4, 5, 6]);
    order.request(const []);
    order.insert(7, 1);
    expect(sorted(order.indices), [0, 1, 2, 3, 4, 5, 6, 7]);
  });

  test('demande avec doublon ou index hors bornes : refusée', () {
    order.request([0, 0, 1, 2, 3, 4]);
    moveInPlace(0);
    expect(sorted(order.indices), [0, 1, 2, 3, 4, 5]);

    order.request([0, 1, 2, 3, 4, 6]);
    moveInPlace(0);
    expect(sorted(order.indices), [0, 1, 2, 3, 4, 5]);
  });

  test("cancelRequest : la demande n'est plus appliquée", () {
    order.request([5, 4, 3, 2, 1, 0]);
    order.cancelRequest();

    moveInPlace(1);

    expect(sorted(order.indices), [0, 1, 2, 3, 4, 5]);
    expect(order.indices, isNot([5, 4, 3, 2, 1, 0]));
  });

  test('la demande est copiée : modifier la liste ensuite est sans effet', () {
    final wanted = [5, 4, 3, 2, 1, 0];
    order.request(wanted);
    wanted
      ..clear()
      ..add(9);

    moveInPlace(0);

    expect(order.indices, [5, 4, 3, 2, 1, 0]);
  });

  test('removeRange seul ne consomme pas la demande', () {
    order.request([4, 0, 2, 3, 1]);

    order.removeRange(1, 2);
    order.insert(5, 1);

    expect(sorted(order.indices), [0, 1, 2, 3, 4, 5]);
    expect(order.indices, isNot([4, 0, 2, 3, 1]));
  });

  test("file vide ou d'un morceau : demande valide appliquée", () {
    final single = QueueShuffleOrder()
      ..request([0])
      ..insert(0, 1);
    expect(single.indices, [0]);

    final empty = QueueShuffleOrder()
      ..request(const [])
      ..insert(0, 0);
    expect(empty.indices, isEmpty);
  });
}
