import 'dart:async';

import 'package:audio_player/services/sleep_timer_controller.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SleepTimerController', () {
    test('start : deadline posée dans le futur proche', () {
      fakeAsync((async) {
        final c = SleepTimerController(onExpire: () async {});
        final before = DateTime.now();
        c.start(const Duration(minutes: 10));

        final deadline = c.deadline.value;
        expect(deadline, isNotNull);
        expect(
          deadline!.difference(before),
          greaterThanOrEqualTo(const Duration(minutes: 10)),
        );
        expect(
          deadline.difference(before),
          lessThan(const Duration(minutes: 10, seconds: 5)),
        );
        c.dispose();
      });
    });

    test('expiration : deadline null puis onExpire, une seule fois', () {
      fakeAsync((async) {
        final events = <String>[];
        late final SleepTimerController c;
        c = SleepTimerController(
          onExpire: () async {
            events.add('expire(deadline=${c.deadline.value})');
          },
        );
        c.start(const Duration(minutes: 5));

        async.elapse(const Duration(minutes: 4, seconds: 59));
        expect(events, isEmpty);
        expect(c.deadline.value, isNotNull);

        async.elapse(const Duration(seconds: 1));
        expect(events, ['expire(deadline=null)']);
        expect(c.deadline.value, isNull);

        async.elapse(const Duration(hours: 1));
        expect(events, hasLength(1));
        c.dispose();
      });
    });

    test("cancel : plus d'expiration, deadline null", () {
      fakeAsync((async) {
        var expired = 0;
        final c = SleepTimerController(onExpire: () async => expired++);
        c.start(const Duration(minutes: 1));
        c.cancel();

        expect(c.deadline.value, isNull);
        async.elapse(const Duration(minutes: 5));
        expect(expired, 0);
        c.dispose();
      });
    });

    test('start annule le précédent timer', () {
      fakeAsync((async) {
        var expired = 0;
        final c = SleepTimerController(onExpire: () async => expired++);
        c.start(const Duration(minutes: 1));
        async.elapse(const Duration(seconds: 30));
        c.start(const Duration(minutes: 2));

        async.elapse(const Duration(seconds: 40));
        expect(expired, 0, reason: "l'ancien timer (1 min) ne doit plus tirer");

        async.elapse(const Duration(minutes: 2));
        expect(expired, 1);
        c.dispose();
      });
    });

    test('cancel sans start : sans effet', () {
      fakeAsync((async) {
        final c = SleepTimerController(onExpire: () async {});
        c.cancel();
        expect(c.deadline.value, isNull);
        c.dispose();
      });
    });

    test('dispose : annule le timer en attente', () {
      fakeAsync((async) {
        var expired = 0;
        final c = SleepTimerController(onExpire: () async => expired++);
        c.start(const Duration(minutes: 1));
        c.dispose();

        async.elapse(const Duration(minutes: 5));
        expect(expired, 0);
      });
    });

    test("notifie les listeners au start puis à l'expiration", () {
      fakeAsync((async) {
        final c = SleepTimerController(onExpire: () async {});
        final values = <bool>[];
        c.deadline.addListener(() => values.add(c.deadline.value != null));

        c.start(const Duration(seconds: 10));
        async.elapse(const Duration(seconds: 10));

        expect(values, [true, false]);
        c.dispose();
      });
    });

    test("expired : émis à l'expiration avant onExpire, pas à cancel", () {
      fakeAsync((async) {
        final events = <String>[];
        final c = SleepTimerController(
          onExpire: () async {
            events.add('onExpire');
          },
        );
        final sub = c.expired.listen((_) => events.add('expired'));

        c.start(const Duration(seconds: 10));
        c.cancel();
        async.elapse(const Duration(seconds: 20));
        expect(events, isEmpty);

        c.start(const Duration(seconds: 10));
        async.elapse(const Duration(seconds: 10));
        expect(events, ['expired', 'onExpire']);

        unawaited(sub.cancel());
        c.dispose();
      });
    });

    test('rejeu après expiration : le timer peut être relancé', () {
      fakeAsync((async) {
        var expired = 0;
        final c = SleepTimerController(onExpire: () async => expired++);
        c.start(const Duration(seconds: 10));
        async.elapse(const Duration(seconds: 10));
        c.start(const Duration(seconds: 10));
        async.elapse(const Duration(seconds: 10));

        expect(expired, 2);
        c.dispose();
      });
    });
  });
}
