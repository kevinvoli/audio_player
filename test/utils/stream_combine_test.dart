import 'dart:async';

import 'package:audio_player/utils/stream_combine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late StreamController<int> ints;
  late StreamController<String> strings;
  late List<String> received;

  Stream<String> combined() => combineLatest2<int, String, String>(
    ints.stream,
    strings.stream,
    (i, s) => '$i$s',
    initialA: 0,
    initialB: 'a',
  );

  setUp(() {
    ints = StreamController<int>.broadcast();
    strings = StreamController<String>.broadcast();
    received = [];
  });

  tearDown(() async {
    await ints.close();
    await strings.close();
  });

  test(
    "l'autre flux garde sa valeur initiale tant qu'il n'a rien émis",
    () async {
      final sub = combined().listen(received.add);
      ints.add(1);
      await pumpEventQueue();
      expect(received, ['1a']);
      await sub.cancel();
    },
  );

  test(
    "chaque événement émet avec la dernière valeur de l'autre flux",
    () async {
      final sub = combined().listen(received.add);
      ints.add(1);
      strings.add('b');
      ints.add(2);
      await pumpEventQueue();
      expect(received, ['1a', '1b', '2b']);
      await sub.cancel();
    },
  );

  test("les erreurs d'une source sont relayées", () async {
    final errors = <Object>[];
    final sub = combined().listen(received.add, onError: errors.add);
    strings.addError('boom');
    await pumpEventQueue();
    expect(errors, ['boom']);
    await sub.cancel();
  });

  test("l'annulation désabonne les deux sources", () async {
    final sub = combined().listen(received.add);
    expect(ints.hasListener, isTrue);
    expect(strings.hasListener, isTrue);
    await sub.cancel();
    expect(ints.hasListener, isFalse);
    expect(strings.hasListener, isFalse);
  });

  test("aucun abonnement tant que personne n'écoute", () {
    combined();
    expect(ints.hasListener, isFalse);
    expect(strings.hasListener, isFalse);
  });

  test('fermé quand les deux sources sont closes', () async {
    var done = false;
    combined().listen(received.add, onDone: () => done = true);
    await ints.close();
    await pumpEventQueue();
    expect(done, isFalse);
    await strings.close();
    await pumpEventQueue();
    expect(done, isTrue);
  });
}
