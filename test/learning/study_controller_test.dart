import 'dart:async';

import 'package:audio_player/learning/models/segment.dart';
import 'package:audio_player/learning/services/study_controller.dart';
import 'package:audio_player/model/ab_loop.dart';
import 'package:audio_player/model/song.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_learning_player_bridge.dart';

Duration ms(int value) => Duration(milliseconds: value);

Segment seg(int index, int startMs, int endMs) => Segment(
  index: index,
  start: ms(startMs),
  end: ms(endMs),
  text: 'Phrase $index',
  source: SegmentSource.lrc,
);

/// Quatre segments contigus de 4 s : 0-4, 4-8, 8-12, 12-16.
List<Segment> contiguous() => [
  for (var i = 0; i < 4; i++) seg(i, i * 4000, (i + 1) * 4000),
];

class _Rig {
  _Rig(this.async, List<Segment> segments)
    : bridge = FakeLearningPlayerBridge() {
    controller = StudyController(bridge, segments);
  }

  final FakeAsync async;
  final FakeLearningPlayerBridge bridge;
  late final StudyController controller;

  int get index => controller.currentIndex.value;
  int get repetition => controller.repetition.value;
  bool get active => controller.active.value;
  List<String> get calls => bridge.calls;

  void tick(int positionMs) {
    bridge.emitPosition(ms(positionMs));
    async.flushMicrotasks();
  }

  void play() {
    bridge.userSetPlaying(playing: true);
    async.flushMicrotasks();
  }

  void elapse(int millis) => async.elapse(ms(millis));

  void settle() => async.flushMicrotasks();

  void clearCalls() => bridge.calls.clear();

  void start({int? fromIndex, StudyMode? mode}) {
    if (mode != null) controller.setMode(mode);
    unawaited(controller.start(fromIndex: fromIndex));
    settle();
  }

  void run(Future<void> Function() command) {
    unawaited(command());
    settle();
  }
}

void _withRig(
  String name,
  void Function(_Rig rig) body, {
  List<Segment>? segments,
}) {
  test(name, () {
    fakeAsync((async) {
      final rig = _Rig(async, segments ?? contiguous());
      body(rig);
      rig.controller.dispose();
      unawaited(rig.bridge.close());
      async.flushMicrotasks();
      expect(async.pendingTimers, isEmpty);
    });
  });
}

const StudyMode _pauseEach = StudyMode(pacing: StudyPacing.pauseEachSegment);

StudyMode _repeat(int? count, {RecallGap gap = RecallGap.none}) =>
    StudyMode(pacing: StudyPacing.repeat, repeatCount: count, recallGap: gap);

StudyMode _continuousGap(RecallGap gap) => StudyMode(recallGap: gap);

void main() {
  group('StudyMode', () {
    test('valeurs par défaut', () {
      const mode = StudyMode();

      expect(mode.pacing, StudyPacing.continuous);
      expect(mode.repeatCount, 2);
      expect(mode.recallGap, RecallGap.none);
      expect(StudyMode.repeatChoices, [1, 2, 3, null]);
    });

    test('égalité et hashCode', () {
      expect(const StudyMode(), const StudyMode());
      expect(const StudyMode().hashCode, const StudyMode().hashCode);
      expect(
        const StudyMode(repeatCount: 3) == const StudyMode(repeatCount: null),
        isFalse,
      );
    });

    test('copyWith : conserve, change et accepte null pour ∞', () {
      const mode = StudyMode(repeatCount: 3);

      expect(mode.copyWith().repeatCount, 3);
      expect(mode.copyWith(repeatCount: null).repeatCount, isNull);
      expect(mode.copyWith(repeatCount: 1).repeatCount, 1);
      expect(
        mode.copyWith(pacing: StudyPacing.repeat).pacing,
        StudyPacing.repeat,
      );
      expect(
        mode.copyWith(recallGap: RecallGap.segment).recallGap,
        RecallGap.segment,
      );
    });

    test('facteurs de silence', () {
      expect(RecallGap.none.factor, 0);
      expect(RecallGap.segment.factor, 1);
      expect(RecallGap.segmentAndHalf.factor, 1.5);
    });
  });

  group('démarrage et arrêt', () {
    _withRig('état initial inactif', (rig) {
      expect(rig.active, isFalse);
      expect(rig.index, -1);
      expect(rig.repetition, 1);
      expect(rig.controller.segments, hasLength(4));
    });

    _withRig('start() efface la boucle A-B avant tout', (rig) {
      rig.bridge.setAbLoop(const AbLoop(start: Duration(seconds: 1)));

      rig.start();

      expect(rig.calls.first, 'clearAbLoop');
      expect(rig.bridge.abLoop.value, isNull);
      expect(rig.active, isTrue);
    });

    _withRig('start() sans index : suit la prochaine position', (rig) {
      rig.start();
      expect(rig.index, -1);

      rig.tick(9000);

      expect(rig.index, 2);
      expect(rig.calls, ['clearAbLoop']);
    });

    _withRig(
      'start() sans index avant le premier segment : segment 0',
      (rig) {
        rig.start();

        rig.tick(500);

        expect(rig.index, 0);
      },
      segments: [seg(0, 2000, 6000), seg(1, 6000, 10000)],
    );

    _withRig('start(fromIndex) : seek au début du segment puis lecture', (rig) {
      rig.start(fromIndex: 2);

      expect(rig.index, 2);
      expect(rig.calls, ['clearAbLoop', 'seek:8000', 'play']);
      expect(rig.active, isTrue);
    });

    _withRig('start(fromIndex) hors bornes : borné', (rig) {
      rig.start(fromIndex: 99);

      expect(rig.index, 3);
      expect(rig.calls, contains('seek:12000'));
    });

    _withRig('liste vide : start() ne fait rien', (rig) {
      rig.start();
      rig.start(fromIndex: 0);
      rig.tick(1000);

      expect(rig.active, isFalse);
      expect(rig.index, -1);
      expect(rig.calls, isEmpty);
    }, segments: const []);

    _withRig('stop() : désactive sans mettre en pause ni seek', (rig) {
      rig.start(fromIndex: 1);
      rig.clearCalls();

      rig.controller.stop();
      rig.tick(8000);
      rig.tick(20000);

      expect(rig.active, isFalse);
      expect(rig.index, -1);
      expect(rig.repetition, 1);
      expect(rig.calls, isEmpty);
    });

    _withRig('stop() pendant un silence : plus aucune reprise', (rig) {
      rig.start(fromIndex: 0, mode: _continuousGap(RecallGap.segment));
      rig.tick(4000);
      rig.clearCalls();

      rig.controller.stop();
      rig.elapse(10000);

      expect(rig.calls, isEmpty);
    });

    _withRig('dispose() : plus aucun seek ensuite, commandes sans effet', (
      rig,
    ) {
      rig.start(fromIndex: 0, mode: _repeat(3));
      rig.clearCalls();

      rig.controller.dispose();
      rig.tick(4000);
      rig.run(rig.controller.next);
      rig.run(() => rig.controller.start(fromIndex: 1));
      rig.elapse(10000);

      expect(rig.calls, isEmpty);
    });

    _withRig('start() relancé : repart proprement', (rig) {
      rig.start(fromIndex: 3);
      rig.start(fromIndex: 0);

      expect(rig.index, 0);
      expect(rig.calls.where((c) => c == 'clearAbLoop'), hasLength(2));
      rig.clearCalls();
      rig.tick(4000);
      expect(rig.index, 1);
    });
  });

  group('continu', () {
    _withRig('sans silence : l’index suit la position, sans intervention', (
      rig,
    ) {
      rig.start(fromIndex: 0);
      rig.clearCalls();

      rig.tick(1000);
      expect(rig.index, 0);
      rig.tick(4100);
      expect(rig.index, 1);
      rig.tick(12000);
      expect(rig.index, 3);
      rig.tick(15900);
      rig.tick(16500);

      expect(rig.index, 3);
      expect(rig.repetition, 1);
      expect(rig.calls, isEmpty);
    });

    _withRig(
      'silence = durée du segment : pause, attente, reprise au suivant',
      (rig) {
        rig.start(fromIndex: 0, mode: _continuousGap(RecallGap.segment));
        rig.clearCalls();

        rig.tick(4000);
        expect(rig.calls, ['pause']);

        rig.elapse(3999);
        expect(rig.calls, ['pause']);

        rig.elapse(1);
        expect(rig.calls, ['pause', 'seek:4000', 'play']);
        expect(rig.index, 1);
        expect(rig.repetition, 1);
      },
    );

    _withRig('silence = durée × 1,5', (rig) {
      rig.start(fromIndex: 0, mode: _continuousGap(RecallGap.segmentAndHalf));
      rig.clearCalls();

      rig.tick(4000);
      rig.elapse(5999);
      expect(rig.calls, ['pause']);

      rig.elapse(1);
      expect(rig.calls, ['pause', 'seek:4000', 'play']);
    });

    _withRig('silence tenant compte de la vitesse (0,5 : durée doublée)', (
      rig,
    ) {
      rig.bridge.setSpeedValue(0.5);
      rig.start(fromIndex: 0, mode: _continuousGap(RecallGap.segment));
      rig.clearCalls();

      rig.tick(4000);
      rig.elapse(7999);
      expect(rig.calls, ['pause']);

      rig.elapse(1);
      expect(rig.calls, ['pause', 'seek:4000', 'play']);
    });

    _withRig('silence tenant compte de la vitesse (2 : durée divisée)', (rig) {
      rig.bridge.setSpeedValue(2);
      rig.start(fromIndex: 0, mode: _continuousGap(RecallGap.segmentAndHalf));
      rig.clearCalls();

      rig.tick(4000);
      rig.elapse(2999);
      expect(rig.calls, ['pause']);

      rig.elapse(1);
      expect(rig.calls, ['pause', 'seek:4000', 'play']);
    });

    _withRig('relance pendant le silence : enchaîne tout de suite', (rig) {
      rig.start(fromIndex: 0, mode: _continuousGap(RecallGap.segment));
      rig.tick(4000);
      rig.clearCalls();

      rig.elapse(1000);
      rig.play();

      expect(rig.calls, ['seek:4000', 'play']);
      expect(rig.index, 1);

      rig.clearCalls();
      rig.elapse(10000);
      expect(rig.calls, isEmpty);
    });

    _withRig('dernier segment : pas de silence', (rig) {
      rig.start(fromIndex: 3, mode: _continuousGap(RecallGap.segment));
      rig.clearCalls();

      rig.tick(15900);
      rig.tick(16000);
      rig.elapse(10000);

      expect(rig.calls, isEmpty);
      expect(rig.active, isTrue);
    });

    _withRig(
      'segments non contigus : reprise au début du suivant',
      (rig) {
        rig.start(fromIndex: 0, mode: _continuousGap(RecallGap.segment));
        rig.clearCalls();

        rig.tick(4000);
        rig.elapse(4000);

        expect(rig.calls, ['pause', 'seek:6000', 'play']);
        expect(rig.index, 1);
      },
      segments: [seg(0, 0, 4000), seg(1, 6000, 10000)],
    );
  });

  group('pause à la fin de chaque segment', () {
    _withRig('pause + seek au début du suivant, index inchangé', (rig) {
      rig.start(fromIndex: 0, mode: _pauseEach);
      rig.clearCalls();

      rig.tick(4000);

      expect(rig.calls, ['pause', 'seek:4000']);
      expect(rig.index, 0);
      expect(rig.bridge.playing, isFalse);
    });

    _withRig('reprise de la lecture : passage au segment suivant', (rig) {
      rig.start(fromIndex: 0, mode: _pauseEach);
      rig.tick(4000);
      rig.clearCalls();

      rig.elapse(60000);
      expect(rig.index, 0);

      rig.play();

      expect(rig.index, 1);
      expect(rig.repetition, 1);
      expect(rig.calls, isEmpty);

      rig.tick(4200);
      rig.tick(8000);
      expect(rig.calls, ['pause', 'seek:8000']);
      expect(rig.index, 1);
    });

    _withRig('recallGap ignoré : aucun minuteur', (rig) {
      rig.start(
        fromIndex: 0,
        mode: _pauseEach.copyWith(recallGap: RecallGap.segmentAndHalf),
      );
      rig.tick(4000);
      rig.clearCalls();

      rig.elapse(60000);

      expect(rig.calls, isEmpty);
      expect(rig.index, 0);
    });

    _withRig('rejouer pendant la pause : rejoue la phrase entendue', (rig) {
      rig.start(fromIndex: 1, mode: _pauseEach);
      rig.tick(8000);
      rig.clearCalls();

      rig.run(rig.controller.replay);

      expect(rig.calls, ['seek:4000', 'play']);
      expect(rig.index, 1);
    });

    _withRig('rejouer après reprise : le segment en cours', (rig) {
      rig.start(fromIndex: 1, mode: _pauseEach);
      rig.tick(8000);
      rig.play();
      rig.clearCalls();

      rig.run(rig.controller.replay);

      expect(rig.calls, ['seek:8000', 'play']);
      expect(rig.index, 2);
    });

    _withRig('dernier segment : pause, puis la reprise termine l’étude', (rig) {
      rig.start(fromIndex: 3, mode: _pauseEach);
      rig.clearCalls();

      rig.tick(15800);

      expect(rig.calls, ['pause']);
      expect(rig.index, 3);
      expect(rig.active, isTrue);

      rig.play();

      expect(rig.active, isFalse);
    });
  });

  group('répéter', () {
    _withRig('2 passages : seek au début puis passage au suivant', (rig) {
      rig.start(fromIndex: 0, mode: _repeat(2));
      rig.clearCalls();

      rig.tick(4000);
      expect(rig.calls, ['seek:0', 'play']);
      expect(rig.index, 0);
      expect(rig.repetition, 2);

      rig.clearCalls();
      rig.tick(100);
      rig.tick(4000);

      expect(rig.index, 1);
      expect(rig.repetition, 1);
      expect(rig.calls, isEmpty);
    });

    _withRig('1 passage : passe directement au suivant', (rig) {
      rig.start(fromIndex: 0, mode: _repeat(1));
      rig.clearCalls();

      rig.tick(4000);

      expect(rig.index, 1);
      expect(rig.repetition, 1);
      expect(rig.calls, isEmpty);
    });

    _withRig('3 passages : compteur 1, 2, 3 puis segment suivant', (rig) {
      rig.start(fromIndex: 0, mode: _repeat(3));
      rig.clearCalls();
      final seen = <int>[rig.repetition];

      rig.tick(4000);
      seen.add(rig.repetition);
      rig.tick(4000);
      seen.add(rig.repetition);
      expect(rig.index, 0);
      expect(rig.calls, ['seek:0', 'play', 'seek:0', 'play']);

      rig.tick(4000);

      expect(seen, [1, 2, 3]);
      expect(rig.index, 1);
      expect(rig.repetition, 1);
    });

    _withRig('∞ : ne quitte jamais le segment', (rig) {
      rig.start(fromIndex: 1, mode: _repeat(null));
      rig.clearCalls();

      for (var i = 0; i < 6; i++) {
        rig.tick(8000);
        rig.tick(4000);
        rig.tick(5000);
      }

      expect(rig.index, 1);
      expect(rig.repetition, 7);
      expect(rig.calls.where((c) => c == 'seek:4000'), hasLength(6));
    });

    _withRig('silence de reprise avant de rejouer, vitesse comprise', (rig) {
      rig.bridge.setSpeedValue(0.5);
      rig.start(fromIndex: 0, mode: _repeat(2, gap: RecallGap.segment));
      rig.clearCalls();

      rig.tick(4000);
      expect(rig.calls, ['pause']);
      expect(rig.repetition, 1);

      rig.elapse(7999);
      expect(rig.calls, ['pause']);

      rig.elapse(1);
      expect(rig.calls, ['pause', 'seek:0', 'play']);
      expect(rig.repetition, 2);
    });

    _withRig('silence ×1,5 aussi avant de passer au suivant', (rig) {
      rig.start(fromIndex: 0, mode: _repeat(1, gap: RecallGap.segmentAndHalf));
      rig.clearCalls();

      rig.tick(4000);
      rig.elapse(5999);
      expect(rig.index, 0);
      expect(rig.calls, ['pause']);

      rig.elapse(1);
      expect(rig.index, 1);
      expect(rig.repetition, 1);
      expect(rig.calls, ['pause', 'seek:4000', 'play']);
    });

    _withRig('relance pendant le silence : enchaîne immédiatement', (rig) {
      rig.start(fromIndex: 0, mode: _repeat(2, gap: RecallGap.segment));
      rig.tick(4000);
      rig.clearCalls();

      rig.play();

      expect(rig.calls, ['seek:0', 'play']);
      expect(rig.repetition, 2);
    });

    _withRig(
      'segments non contigus : saute l’intervalle au passage suivant',
      (rig) {
        rig.start(fromIndex: 0, mode: _repeat(1));
        rig.clearCalls();

        rig.tick(4000);

        expect(rig.calls, ['seek:6000']);
        expect(rig.index, 1);
      },
      segments: [seg(0, 0, 4000), seg(1, 6000, 10000)],
    );

    _withRig('seek légèrement avant le début : repetition conservé', (rig) {
      rig.start(fromIndex: 1, mode: _repeat(3));
      rig.tick(8000);
      expect(rig.repetition, 2);

      rig.tick(3850);

      expect(rig.index, 1);
      expect(rig.repetition, 2);
    });
  });

  group('dernier segment', () {
    _withRig('répète avant la fin du morceau grâce à la marge', (rig) {
      rig.start(fromIndex: 3, mode: _repeat(2));
      rig.clearCalls();

      rig.tick(15600);
      expect(rig.calls, isEmpty);

      rig.tick(15700);

      expect(rig.calls, ['seek:12000', 'play']);
      expect(rig.repetition, 2);
    });

    _withRig('dernier passage : pause et fin de l’étude', (rig) {
      rig.start(fromIndex: 3, mode: _repeat(1));
      rig.clearCalls();

      rig.tick(15900);

      expect(rig.calls, ['pause']);
      expect(rig.active, isFalse);
      expect(rig.index, -1);
    });

    _withRig('dernier passage avec silence : fin après le silence', (rig) {
      rig.start(fromIndex: 3, mode: _repeat(1, gap: RecallGap.segment));
      rig.clearCalls();

      rig.tick(15900);
      expect(rig.active, isTrue);

      rig.elapse(4000);

      expect(rig.calls, ['pause']);
      expect(rig.active, isFalse);
    });

    _withRig(
      'segment plus court que la marge : marge réduite de moitié',
      (rig) {
        rig.start(fromIndex: 1, mode: _repeat(2));
        rig.clearCalls();

        rig.tick(2000);
        expect(rig.calls, isEmpty);

        rig.tick(2100);
        expect(rig.calls, ['seek:2000', 'play']);
      },
      segments: [seg(0, 0, 2000), seg(1, 2000, 2200)],
    );
  });

  group('navigation', () {
    _withRig('next : segment suivant, repetition remis à 1', (rig) {
      rig.start(fromIndex: 0, mode: _repeat(3));
      rig.tick(4000);
      expect(rig.repetition, 2);
      rig.clearCalls();

      rig.run(rig.controller.next);

      expect(rig.calls, ['seek:4000', 'play']);
      expect(rig.index, 1);
      expect(rig.repetition, 1);
    });

    _withRig('next sur le dernier segment : sans effet', (rig) {
      rig.start(fromIndex: 3);
      rig.clearCalls();

      rig.run(rig.controller.next);

      expect(rig.calls, isEmpty);
      expect(rig.index, 3);
    });

    _withRig('previous : segment précédent', (rig) {
      rig.start(fromIndex: 2);
      rig.clearCalls();

      rig.run(rig.controller.previous);

      expect(rig.calls, ['seek:4000', 'play']);
      expect(rig.index, 1);
    });

    _withRig('previous sur le premier segment : le rejoue', (rig) {
      rig.start(fromIndex: 0);
      rig.clearCalls();

      rig.run(rig.controller.previous);

      expect(rig.calls, ['seek:0', 'play']);
      expect(rig.index, 0);
    });

    _withRig('replay : rejoue le segment courant', (rig) {
      rig.start(fromIndex: 2, mode: _repeat(3));
      rig.tick(12000);
      rig.clearCalls();

      rig.run(rig.controller.replay);

      expect(rig.calls, ['seek:8000', 'play']);
      expect(rig.index, 2);
      expect(rig.repetition, 1);
    });

    _withRig('goTo : bornes respectées', (rig) {
      rig.start(fromIndex: 1);
      rig.clearCalls();

      rig.run(() => rig.controller.goTo(-1));
      rig.run(() => rig.controller.goTo(4));
      expect(rig.calls, isEmpty);
      expect(rig.index, 1);

      rig.run(() => rig.controller.goTo(3));
      expect(rig.calls, ['seek:12000', 'play']);
      expect(rig.index, 3);
    });

    _withRig('commandes sans étude active : sans effet', (rig) {
      rig.run(rig.controller.next);
      rig.run(rig.controller.previous);
      rig.run(rig.controller.replay);
      rig.run(() => rig.controller.goTo(1));

      expect(rig.calls, isEmpty);
      expect(rig.active, isFalse);
    });

    _withRig('commande avant la première position : base segment 0', (rig) {
      rig.start();

      rig.run(rig.controller.next);

      expect(rig.index, 1);
      expect(rig.calls, ['clearAbLoop', 'seek:4000', 'play']);
    });

    _withRig('une commande annule le silence en cours', (rig) {
      rig.start(fromIndex: 0, mode: _continuousGap(RecallGap.segment));
      rig.tick(4000);
      rig.clearCalls();

      rig.run(() => rig.controller.goTo(2));
      expect(rig.calls, ['seek:8000', 'play']);

      rig.clearCalls();
      rig.elapse(10000);
      expect(rig.calls, isEmpty);
      expect(rig.index, 2);
    });

    _withRig('une commande annule l’attente de reprise (pause par segment)', (
      rig,
    ) {
      rig.start(fromIndex: 0, mode: _pauseEach);
      rig.tick(4000);

      rig.run(() => rig.controller.goTo(3));
      rig.clearCalls();
      rig.play();

      expect(rig.index, 3);
      expect(rig.calls, isEmpty);
    });
  });

  group('seek externe', () {
    _withRig('continu : resynchronise l’index, repetition à 1', (rig) {
      rig.start(fromIndex: 0, mode: _repeat(3));
      rig.tick(4000);
      expect(rig.repetition, 2);

      rig.tick(13000);

      expect(rig.index, 3);
      expect(rig.repetition, 1);
    });

    _withRig('retour en arrière : resynchronise', (rig) {
      rig.start(fromIndex: 2, mode: _repeat(3));
      rig.tick(12000);
      rig.tick(3000);

      expect(rig.index, 0);
      expect(rig.repetition, 1);
    });

    _withRig('pendant le silence : annule la reprise et resynchronise', (rig) {
      rig.start(fromIndex: 0, mode: _repeat(2, gap: RecallGap.segment));
      rig.tick(4000);
      rig.clearCalls();

      rig.tick(13000);
      rig.elapse(10000);

      expect(rig.index, 3);
      expect(rig.repetition, 1);
      expect(rig.calls, isEmpty);
    });

    _withRig('pendant l’attente (pause par segment) : resynchronise', (rig) {
      rig.start(fromIndex: 0, mode: _pauseEach);
      rig.tick(4000);
      rig.clearCalls();

      rig.tick(13000);
      expect(rig.index, 3);

      rig.play();
      expect(rig.index, 3);
      expect(rig.calls, isEmpty);
    });

    _withRig(
      'attente (pause par segment) : seek imprécis juste avant le suivant',
      (rig) {
        rig.start(fromIndex: 0, mode: _pauseEach);
        rig.tick(4000);
        rig.clearCalls();

        rig.tick(3900);
        rig.play();

        expect(rig.index, 1);
        expect(rig.calls, isEmpty);
      },
    );

    _withRig('fenêtre de fin : juste dedans', (rig) {
      rig.start(fromIndex: 0, mode: _repeat(2));
      rig.clearCalls();

      rig.tick(4599);

      expect(rig.calls, ['seek:0', 'play']);
      expect(rig.repetition, 2);
    });

    _withRig('fenêtre de fin : juste dehors = seek externe', (rig) {
      rig.start(fromIndex: 0, mode: _repeat(2));
      rig.clearCalls();

      rig.tick(4600);

      expect(rig.calls, isEmpty);
      expect(rig.index, 1);
      expect(rig.repetition, 1);
    });

    _withRig('fenêtre de fin élargie à 2x', (rig) {
      rig.bridge.setSpeedValue(2);
      rig.start(fromIndex: 0, mode: _repeat(2));
      rig.clearCalls();

      rig.tick(5199);
      expect(rig.calls, ['seek:0', 'play']);

      rig.clearCalls();
      rig.start(fromIndex: 0, mode: _repeat(2));
      rig.clearCalls();
      rig.tick(5200);
      expect(rig.calls, isEmpty);
      expect(rig.index, 1);
    });

    _withRig('dernier segment à 2x : marge doublée', (rig) {
      rig.bridge.setSpeedValue(2);
      rig.start(fromIndex: 3, mode: _repeat(2));
      rig.clearCalls();

      rig.tick(15399);
      expect(rig.calls, isEmpty);

      rig.tick(15400);
      expect(rig.calls, ['seek:12000', 'play']);
    });

    _withRig('dernier segment : seek dans l’outro hors fenêtre = externe', (
      rig,
    ) {
      rig.start(fromIndex: 3, mode: _repeat(2));
      rig.clearCalls();

      rig.tick(16600);

      expect(rig.calls, isEmpty);
      expect(rig.index, 3);
      expect(rig.repetition, 1);

      rig.tick(16599);
      expect(rig.calls, ['seek:12000', 'play']);
    });

    _withRig('avance loin de la fin du segment : pas une fin de passage', (
      rig,
    ) {
      rig.start(fromIndex: 0, mode: _repeat(2));
      rig.clearCalls();

      rig.tick(7000);

      expect(rig.index, 1);
      expect(rig.calls, isEmpty);
    });
  });

  group('changement de mode', () {
    _withRig('setMode notifie et annule un silence en cours', (rig) {
      rig.start(fromIndex: 0, mode: _continuousGap(RecallGap.segment));
      rig.tick(4000);
      rig.clearCalls();

      var notifications = 0;
      rig.controller.mode.addListener(() => notifications++);
      rig.controller.setMode(const StudyMode());
      rig.elapse(10000);

      expect(notifications, 1);
      expect(rig.controller.mode.value, const StudyMode());
      expect(rig.calls, isEmpty);
    });

    _withRig('pendant l’attente (pause par segment) : applique l’avance', (
      rig,
    ) {
      rig.start(fromIndex: 0, mode: _pauseEach);
      rig.tick(4000);
      expect(rig.index, 0);

      rig.controller.setMode(const StudyMode());

      expect(rig.index, 1);
      expect(rig.repetition, 1);
    });

    _withRig('même mode : sans effet sur le silence', (rig) {
      final gap = _continuousGap(RecallGap.segment);
      rig.start(fromIndex: 0, mode: gap);
      rig.tick(4000);
      rig.clearCalls();

      rig.controller.setMode(gap);
      rig.elapse(4000);

      expect(rig.calls, ['seek:4000', 'play']);
    });
  });

  group('changement de morceau', () {
    _withRig('autre chemin : arrête l’étude et annule le silence', (rig) {
      rig.start(fromIndex: 0, mode: _continuousGap(RecallGap.segment));
      rig.tick(4000);
      rig.clearCalls();

      rig.bridge.emitSong(Song(path: 'b.mp3'));
      rig.settle();
      rig.elapse(10000);
      rig.tick(8000);

      expect(rig.active, isFalse);
      expect(rig.index, -1);
      expect(rig.calls, isEmpty);
    });

    _withRig('même chemin : l’étude continue', (rig) {
      rig.start(fromIndex: 0);

      rig.bridge.emitSong(Song(path: 'a.mp3'));
      rig.settle();

      expect(rig.active, isTrue);
      expect(rig.index, 0);
    });
  });

  group('minuterie de sommeil', () {
    _withRig('expiration pendant le silence : aucune reprise de lecture', (
      rig,
    ) {
      rig.start(fromIndex: 0, mode: _continuousGap(RecallGap.segment));
      rig.tick(4000);
      rig.clearCalls();

      rig.bridge.expireSleepTimer();
      rig.settle();
      rig.elapse(10000);
      rig.tick(8000);

      expect(rig.active, isFalse);
      expect(rig.index, -1);
      expect(rig.calls, isEmpty);
    });

    _withRig('expiration en mode répéter sans fin : plus de relecture', (rig) {
      rig.start(fromIndex: 0, mode: _repeat(null, gap: RecallGap.segment));
      rig.tick(4000);
      rig.clearCalls();

      rig.bridge.expireSleepTimer();
      rig.settle();
      rig.elapse(60000);

      expect(rig.active, isFalse);
      expect(rig.calls, isEmpty);
    });

    _withRig('expiration sans étude active : sans effet', (rig) {
      rig.bridge.expireSleepTimer();
      rig.settle();

      expect(rig.active, isFalse);
      expect(rig.calls, isEmpty);
    });
  });

  group('exclusion avec la boucle A-B', () {
    _withRig('poser un repère A arrête l’étude', (rig) {
      rig.start(fromIndex: 1);
      rig.clearCalls();

      rig.bridge.setAbLoop(const AbLoop(start: Duration(seconds: 5)));
      rig.tick(8000);

      expect(rig.active, isFalse);
      expect(rig.index, -1);
      expect(rig.calls, isEmpty);
    });

    _withRig('effacer la boucle n’arrête pas l’étude', (rig) {
      rig.start(fromIndex: 1);

      rig.bridge.setAbLoop(null);

      expect(rig.active, isTrue);
    });

    _withRig('relancer l’étude après un arrêt', (rig) {
      rig.start(fromIndex: 1);
      rig.controller.stop();
      rig.start(fromIndex: 2);

      expect(rig.active, isTrue);
      expect(rig.bridge.abLoop.value, isNull);
    });
  });

  group('seek refusé et concurrent', () {
    late List<String?> logs;
    late DebugPrintCallback originalDebugPrint;

    setUp(() {
      logs = <String?>[];
      originalDebugPrint = debugPrint;
      debugPrint = (message, {wrapWidth}) => logs.add(message);
    });

    tearDown(() => debugPrint = originalDebugPrint);

    _withRig('seek qui lève : loggé, garde relâchée, pas de crash', (rig) {
      rig.start(fromIndex: 0);
      rig.bridge.seekError = StateError('refusé');
      rig.clearCalls();

      rig.run(rig.controller.next);

      expect(logs.single, contains('refusé'));
      expect(rig.calls, ['seek:4000']);
      expect(rig.active, isTrue);

      rig.bridge.seekError = null;
      rig.clearCalls();
      rig.run(rig.controller.next);

      expect(rig.calls, ['seek:8000', 'play']);
      expect(rig.index, 2);
    });

    _withRig('seek qui lève en fin de passage : état cohérent', (rig) {
      rig.start(fromIndex: 0, mode: _pauseEach);
      rig.bridge.seekError = StateError('refusé');
      rig.clearCalls();

      rig.tick(4000);

      expect(logs, hasLength(1));
      expect(rig.active, isTrue);
      expect(rig.index, 0);

      rig.bridge.seekError = null;
      rig.clearCalls();
      rig.play();

      expect(rig.index, 1);
      expect(rig.calls, isEmpty);

      rig.tick(4200);
      rig.tick(8000);
      expect(rig.calls, ['pause', 'seek:8000']);
    });

    _withRig('commande pendant un seek en cours : ignorée', (rig) {
      rig.start(fromIndex: 0);
      final gate = Completer<void>();
      rig.bridge.seekGate = gate;
      rig.clearCalls();

      rig.run(rig.controller.next);
      rig.run(() => rig.controller.goTo(3));

      expect(rig.calls, ['seek:4000']);
      expect(rig.index, 1);

      rig.bridge.seekGate = null;
      gate.complete();
      rig.settle();
      expect(rig.calls, ['seek:4000', 'play']);

      rig.clearCalls();
      rig.run(() => rig.controller.goTo(3));
      expect(rig.calls, ['seek:12000', 'play']);
    });

    _withRig('positions ignorées pendant un seek en cours', (rig) {
      rig.start(fromIndex: 0, mode: _repeat(3));
      rig.tick(4000);
      expect(rig.repetition, 2);
      final gate = Completer<void>();
      rig.bridge.seekGate = gate;
      rig.run(rig.controller.next);
      rig.clearCalls();

      rig.tick(4000);
      rig.tick(13000);

      expect(rig.calls, isEmpty);
      expect(rig.index, 1);

      rig.bridge.seekGate = null;
      gate.complete();
      rig.settle();
    });

    _withRig('repère A-B posé pendant un seek en cours : étude arrêtée', (rig) {
      rig.start(fromIndex: 0);
      final gate = Completer<void>();
      rig.bridge.seekGate = gate;
      rig.clearCalls();
      rig.run(rig.controller.next);

      rig.bridge.setAbLoop(const AbLoop(start: Duration(seconds: 5)));
      gate.complete();
      rig.settle();

      expect(rig.active, isFalse);
      expect(rig.calls, ['seek:4000']);
    });

    _withRig('changement de morceau pendant un seek en cours : arrêtée', (rig) {
      rig.start(fromIndex: 0);
      final gate = Completer<void>();
      rig.bridge.seekGate = gate;
      rig.clearCalls();
      rig.run(rig.controller.next);

      rig.bridge.emitSong(Song(path: 'b.mp3'));
      rig.settle();
      gate.complete();
      rig.settle();

      expect(rig.active, isFalse);
      expect(rig.calls, ['seek:4000']);
    });

    _withRig('stop() pendant un seek : pas de lecture ensuite', (rig) {
      rig.start(fromIndex: 0);
      final gate = Completer<void>();
      rig.bridge.seekGate = gate;
      rig.clearCalls();
      rig.run(rig.controller.next);

      rig.controller.stop();
      gate.complete();
      rig.settle();

      expect(rig.calls, ['seek:4000']);
      expect(rig.active, isFalse);
    });
  });
}
