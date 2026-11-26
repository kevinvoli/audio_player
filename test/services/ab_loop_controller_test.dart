import 'dart:async';

import 'package:audio_player/services/ab_loop_controller.dart';
import 'package:flutter_test/flutter_test.dart';

class _Harness {
  final position = StreamController<Duration>();
  final source = StreamController<Object?>();
  final seeks = <Duration>[];
  Completer<void>? seekGate;
  late final AbLoopController controller;

  _Harness({Future<void> Function(Duration)? onSeek}) {
    controller = AbLoopController(
      positionStream: position.stream,
      currentSourceStream: source.stream,
      seek:
          onSeek ??
          (p) {
            seeks.add(p);
            return seekGate?.future ?? Future<void>.value();
          },
    );
  }

  AbLoop? get loop => controller.loop.value;

  Future<void> pump() => Future<void>.delayed(Duration.zero);

  Future<void> emitPosition(Duration d) async {
    position.add(d);
    await pump();
  }

  Future<void> emitSource(Object? src) async {
    source.add(src);
    await pump();
  }

  Future<void> close() async {
    controller.dispose();
    await position.close();
    await source.close();
  }
}

Duration s(int seconds) => Duration(seconds: seconds);

void main() {
  late _Harness h;

  setUp(() => h = _Harness());
  tearDown(() => h.close());

  group('setStart / setEnd', () {
    test('état initial : pas de boucle', () {
      expect(h.loop, isNull);
    });

    test('setStart sans boucle : start posé, end null', () {
      h.controller.setStart(s(3));
      expect(h.loop!.start, s(3));
      expect(h.loop!.end, isNull);
    });

    test('setStart conserve end si end > nouveau start', () {
      h.controller.setStart(s(2));
      h.controller.setEnd(s(10));
      h.controller.setStart(s(5));
      expect(h.loop!.start, s(5));
      expect(h.loop!.end, s(10));
    });

    test('setStart efface end si end <= nouveau start', () {
      h.controller.setStart(s(2));
      h.controller.setEnd(s(10));
      h.controller.setStart(s(10));
      expect(h.loop!.start, s(10));
      expect(h.loop!.end, isNull);

      h.controller.setEnd(s(20));
      h.controller.setStart(s(30));
      expect(h.loop!.end, isNull);
    });

    test('setEnd sans boucle : crée start = zero', () {
      h.controller.setEnd(s(8));
      expect(h.loop!.start, Duration.zero);
      expect(h.loop!.end, s(8));
    });

    test('setEnd ignoré si position <= start', () {
      h.controller.setStart(s(5));
      h.controller.setEnd(s(5));
      expect(h.loop!.end, isNull);
      h.controller.setEnd(s(2));
      expect(h.loop!.end, isNull);
    });

    test('setEnd ignoré à zéro sans boucle (position <= zero)', () {
      h.controller.setEnd(Duration.zero);
      expect(h.loop, isNull);
    });

    test('setEnd ignoré ne modifie pas une boucle complète', () {
      h.controller.setStart(s(2));
      h.controller.setEnd(s(10));
      h.controller.setEnd(s(1));
      expect(h.loop!.start, s(2));
      expect(h.loop!.end, s(10));
    });

    test('setEnd remplace un end existant', () {
      h.controller.setStart(s(2));
      h.controller.setEnd(s(10));
      h.controller.setEnd(s(7));
      expect(h.loop!.end, s(7));
    });

    test('clear supprime la boucle', () {
      h.controller.setStart(s(2));
      h.controller.clear();
      expect(h.loop, isNull);
    });

    test('notifie les listeners du loop', () {
      var calls = 0;
      h.controller.loop.addListener(() => calls++);
      h.controller.setStart(s(1));
      h.controller.setEnd(s(4));
      h.controller.clear();
      expect(calls, 3);
    });
  });

  group('seek de boucle', () {
    setUp(() {
      h.controller.setStart(s(2));
      h.controller.setEnd(s(5));
    });

    test('position < end : pas de seek', () async {
      await h.emitPosition(s(4));
      expect(h.seeks, isEmpty);
    });

    test('position >= end : seek vers start', () async {
      await h.emitPosition(s(5));
      expect(h.seeks, [s(2)]);
    });

    test('position après end : seek vers start', () async {
      await h.emitPosition(s(6));
      expect(h.seeks, [s(2)]);
    });

    test('boucle sans end : pas de seek', () async {
      h.controller.setStart(s(6));
      expect(h.loop!.end, isNull);
      await h.emitPosition(s(100));
      expect(h.seeks, isEmpty);
    });

    test('sans boucle : pas de seek', () async {
      h.controller.clear();
      await h.emitPosition(s(100));
      expect(h.seeks, isEmpty);
    });

    test(
      "verrou anti-rafale : un seul seek tant qu'un seek est en cours",
      () async {
        h.seekGate = Completer<void>();

        await h.emitPosition(s(5));
        await h.emitPosition(s(5));
        await h.emitPosition(s(6));
        expect(h.seeks, hasLength(1));

        h.seekGate!.complete();
        await h.pump();
        h.seekGate = null;

        await h.emitPosition(s(6));
        expect(h.seeks, hasLength(2));
      },
    );

    test('après clear : plus de seek', () async {
      h.controller.clear();
      await h.emitPosition(s(9));
      expect(h.seeks, isEmpty);
    });
  });

  group('seek en erreur', () {
    test('seek en erreur : aucune erreur non gérée, verrou libéré', () async {
      var attempts = 0;
      final uncaught = <Object>[];

      await runZonedGuarded(() async {
        final failing = _Harness(
          onSeek: (_) async {
            attempts++;
            throw StateError('seek KO');
          },
        );
        failing.controller.setStart(s(1));
        failing.controller.setEnd(s(3));
        await failing.emitPosition(s(3));
        await failing.emitPosition(s(3));
        await failing.close();
      }, (error, _) => uncaught.add(error));

      expect(attempts, 2);
      expect(uncaught, isEmpty);
    });

    test('seek synchrone qui lève : aucune erreur non gérée', () async {
      final uncaught = <Object>[];

      await runZonedGuarded(() async {
        final failing = _Harness(onSeek: (_) => throw StateError('sync KO'));
        failing.controller.setStart(s(1));
        failing.controller.setEnd(s(3));
        await failing.emitPosition(s(3));
        await failing.close();
      }, (error, _) => uncaught.add(error));

      expect(uncaught, isEmpty);
    });
  });

  group('changement de source', () {
    const a = 'source-a';
    const b = 'source-b';

    test('une source émise efface la boucle', () async {
      h.controller.setStart(s(2));
      h.controller.setEnd(s(5));
      await h.emitSource(a);
      expect(h.loop, isNull);
    });

    test(
      'même source répétée (ex. suppression avant la courante) : boucle conservée',
      () async {
        await h.emitSource(a);
        h.controller.setStart(s(2));
        h.controller.setEnd(s(5));
        await h.emitSource(a);
        await h.emitSource(a);
        expect(h.loop, isNotNull);
      },
    );

    test('nouvelle source : boucle effacée', () async {
      await h.emitSource(a);
      h.controller.setStart(s(2));
      await h.emitSource(b);
      expect(h.loop, isNull);
    });

    test('source null puis valeur : chaque changement efface', () async {
      await h.emitSource(null);
      h.controller.setStart(s(2));
      await h.emitSource(null);
      expect(h.loop, isNotNull);
      await h.emitSource(a);
      expect(h.loop, isNull);
    });

    test(
      'retour à une source précédente (a, b, a) : efface à chaque fois',
      () async {
        await h.emitSource(a);
        h.controller.setStart(s(1));
        await h.emitSource(b);
        h.controller.setStart(s(1));
        await h.emitSource(a);
        expect(h.loop, isNull);
      },
    );
  });

  group('dispose', () {
    test("après dispose, les streams n'ont plus d'effet", () async {
      final extra = _Harness();
      extra.controller.setStart(s(1));
      extra.controller.setEnd(s(2));
      extra.controller.dispose();

      await extra.emitPosition(s(9));
      expect(extra.seeks, isEmpty);
      await extra.position.close();
      await extra.source.close();
    });
  });
}
