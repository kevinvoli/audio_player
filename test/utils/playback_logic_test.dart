import 'dart:async';

import 'package:audio_player/model/ab_loop.dart';
import 'package:audio_player/utils/playback_logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('sliderBounds', () {
    test('durée connue : max en ms et valeur inchangée', () {
      final b = sliderBounds(
        const Duration(seconds: 5),
        const Duration(seconds: 10),
      );
      expect(b.max, 10000);
      expect(b.value, 5000);
    });

    test('durée null : max vaut 1 et valeur clampée', () {
      final b = sliderBounds(const Duration(seconds: 5), null);
      expect(b.max, 1);
      expect(b.value, 1);
    });

    test('durée zéro : max vaut 1', () {
      final b = sliderBounds(Duration.zero, Duration.zero);
      expect(b.max, 1);
      expect(b.value, 0);
    });

    test('position au-delà de la durée : clampée au max', () {
      final b = sliderBounds(
        const Duration(seconds: 20),
        const Duration(seconds: 10),
      );
      expect(b.value, b.max);
    });

    test('position négative : clampée à 0', () {
      final b = sliderBounds(
        const Duration(seconds: -3),
        const Duration(seconds: 10),
      );
      expect(b.value, 0);
    });

    test('invariant 0 <= value <= max sur un balayage', () {
      for (final d in [null, Duration.zero, const Duration(seconds: 1)]) {
        for (var ms = -500; ms <= 2000; ms += 250) {
          final b = sliderBounds(Duration(milliseconds: ms), d);
          expect(b.value, inInclusiveRange(0, b.max));
          expect(b.max, greaterThanOrEqualTo(1));
        }
      }
    });
  });

  group('resolveRestoreIndex', () {
    test('liste vide : 0', () {
      expect(
        resolveRestoreIndex(restoredPaths: [], savedPath: 'a', savedIndex: 5),
        0,
      );
    });

    test('chemin retrouvé : son index prime sur savedIndex', () {
      expect(
        resolveRestoreIndex(
          restoredPaths: ['a', 'b', 'c'],
          savedPath: 'c',
          savedIndex: 0,
        ),
        2,
      );
    });

    test('chemin absent : savedIndex utilisé', () {
      expect(
        resolveRestoreIndex(
          restoredPaths: ['a', 'b', 'c'],
          savedPath: 'zzz',
          savedIndex: 1,
        ),
        1,
      );
    });

    test('savedPath null : savedIndex utilisé', () {
      expect(resolveRestoreIndex(restoredPaths: ['a', 'b'], savedIndex: 1), 1);
    });

    test('savedIndex hors bornes : borné', () {
      expect(resolveRestoreIndex(restoredPaths: ['a', 'b'], savedIndex: 9), 1);
      expect(resolveRestoreIndex(restoredPaths: ['a', 'b'], savedIndex: -4), 0);
    });

    test('valeurs par défaut : 0', () {
      expect(resolveRestoreIndex(restoredPaths: ['a', 'b']), 0);
    });

    test('doublons : premier index retourné', () {
      expect(
        resolveRestoreIndex(restoredPaths: ['a', 'b', 'a'], savedPath: 'a'),
        0,
      );
    });
  });

  group('shouldLoopBack', () {
    const loop = AbLoop(start: Duration(seconds: 2), end: Duration(seconds: 5));

    test('boucle null : false', () {
      expect(shouldLoopBack(const Duration(seconds: 10), null), isFalse);
    });

    test('end null : false', () {
      expect(
        shouldLoopBack(
          const Duration(seconds: 10),
          const AbLoop(start: Duration(seconds: 1)),
        ),
        isFalse,
      );
    });

    test('avant end : false', () {
      expect(shouldLoopBack(const Duration(seconds: 4), loop), isFalse);
    });

    test('exactement à end : true', () {
      expect(shouldLoopBack(const Duration(seconds: 5), loop), isTrue);
    });

    test('après end : true', () {
      expect(shouldLoopBack(const Duration(seconds: 6), loop), isTrue);
    });
  });

  group('indexAfterRemoval', () {
    test('suppression avant le courant : décrémente', () {
      expect(indexAfterRemoval(currentIndex: 3, removedIndex: 1), 2);
    });

    test('suppression du courant : inchangé', () {
      expect(indexAfterRemoval(currentIndex: 3, removedIndex: 3), 3);
    });

    test('suppression après le courant : inchangé', () {
      expect(indexAfterRemoval(currentIndex: 3, removedIndex: 5), 3);
    });

    test('suppression de 0 quand courant 0 : inchangé (pas de -1)', () {
      expect(indexAfterRemoval(currentIndex: 0, removedIndex: 0), 0);
    });
  });

  group('indexAfterInsertion', () {
    test('insertion avant le courant : incrémente', () {
      expect(indexAfterInsertion(currentIndex: 3, insertedIndex: 1), 4);
    });

    test('insertion à la position du courant : incrémente', () {
      expect(indexAfterInsertion(currentIndex: 3, insertedIndex: 3), 4);
    });

    test('insertion après le courant : inchangé', () {
      expect(indexAfterInsertion(currentIndex: 3, insertedIndex: 4), 3);
    });
  });

  group('shouldRestartTrack', () {
    test('seuil de redémarrage : 3 secondes', () {
      expect(restartThreshold, const Duration(seconds: 3));
    });

    test('au-delà du seuil avec précédent : redémarre la piste', () {
      expect(
        shouldRestartTrack(const Duration(seconds: 4), hasPrevious: true),
        isTrue,
      );
    });

    test('exactement au seuil avec précédent : change de piste', () {
      expect(shouldRestartTrack(restartThreshold, hasPrevious: true), isFalse);
    });

    test('juste au-dessus du seuil : redémarre', () {
      expect(
        shouldRestartTrack(
          restartThreshold + const Duration(milliseconds: 1),
          hasPrevious: true,
        ),
        isTrue,
      );
    });

    test('en deçà du seuil avec précédent : change de piste', () {
      expect(shouldRestartTrack(Duration.zero, hasPrevious: true), isFalse);
      expect(
        shouldRestartTrack(const Duration(seconds: 1), hasPrevious: true),
        isFalse,
      );
    });

    test('sans précédent : redémarre quelle que soit la position', () {
      expect(shouldRestartTrack(Duration.zero, hasPrevious: false), isTrue);
      expect(
        shouldRestartTrack(const Duration(minutes: 5), hasPrevious: false),
        isTrue,
      );
    });
  });

  group('skipSequenceTransitions', () {
    late StreamController<_FakeState> controller;
    late List<String> emitted;
    late StreamSubscription<String> sub;

    setUp(() {
      controller = StreamController<_FakeState>();
      emitted = [];
      sub = skipSequenceTransitions<_FakeState, String>(
        controller.stream,
        sequenceOf: (s) => s.sequence,
        select: (s) => s.sources[s.index],
      ).listen(emitted.add);
    });

    tearDown(() async {
      unawaited(controller.close());
      await sub.asFuture<void>();
      await sub.cancel();
    });

    Future<void> emit(_FakeState s) async {
      controller.add(s);
      await Future<void>.delayed(Duration.zero);
    }

    test('la 1re émission passe toujours', () async {
      await emit(_FakeState(['a', 'b'], 0, Object()));
      expect(emitted, ['a']);
    });

    test('séquence stable : toutes les émissions passent', () async {
      final seq = Object();
      await emit(_FakeState(['a', 'b'], 0, seq));
      await emit(_FakeState(['a', 'b'], 0, seq));
      await emit(_FakeState(['a', 'b'], 1, seq));
      expect(emitted, ['a', 'a', 'b']);
    });

    test(
      'remove avant la courante : la source transitoire est ignorée '
      "(séquence changée + ancien index), l'émission corrigée passe",
      () async {
        final seq1 = Object();
        await emit(_FakeState(['x', 'a', 'b'], 1, seq1));
        final seq2 = Object();
        await emit(_FakeState(['a', 'b'], 1, seq2));
        await emit(_FakeState(['a', 'b'], 0, seq2));
        expect(emitted, ['a', 'a']);
        expect(emitted, isNot(contains('b')));
      },
    );

    test(
      'nouvelle séquence : sa 1re émission est ignorée, la suivante passe',
      () async {
        final seq1 = Object();
        final seq2 = Object();
        await emit(_FakeState(['a'], 0, seq1));
        await emit(_FakeState(['c', 'd'], 0, seq2));
        expect(emitted, ['a']);
        await emit(_FakeState(['c', 'd'], 0, seq2));
        await emit(_FakeState(['c', 'd'], 1, seq2));
        expect(emitted, ['a', 'c', 'd']);
      },
    );

    test('séquence changée sans émission stable ensuite : rien émis', () async {
      await emit(_FakeState(['a'], 0, Object()));
      await emit(_FakeState(['b'], 0, Object()));
      await emit(_FakeState(['c'], 0, Object()));
      expect(emitted, ['a']);
    });
  });
}

class _FakeState {
  _FakeState(this.sources, this.index, this.sequence);

  final List<String> sources;
  final int index;
  final Object sequence;
}
