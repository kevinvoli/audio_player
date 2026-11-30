import 'dart:async';
import 'dart:typed_data';

import 'package:audio_player/widget/player/dominant_color_controller.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../factories/song_factory.dart';

void main() {
  const red = Color(0xFFAA0000);
  const blue = Color(0xFF0000AA);
  // Le premier octet identifie la pochette : 1 donne rouge, 2 donne bleu.
  final bytesA = Uint8List.fromList([1, 0, 0, 0]);
  final bytesB = Uint8List.fromList([2, 0, 0, 0]);
  final songA = buildSong(path: '/musique/a.mp3');
  final songB = buildSong(path: '/musique/b.mp3');

  late Map<String, Completer<Uint8List?>> loads;

  Future<Color?> extractByTag(Uint8List bytes) async => switch (bytes.first) {
    1 => red,
    2 => blue,
    _ => null,
  };

  DominantColorController build({
    DominantColorExtractor? extract,
    Duration timeout = DominantColorController.defaultTimeout,
  }) => DominantColorController(
    loadBytes: (path) => (loads[path] ??= Completer<Uint8List?>()).future,
    extract: extract ?? extractByTag,
    timeout: timeout,
  );

  setUp(() => loads = {});

  test('valeur initiale : fallback', () {
    expect(build().value, DominantColorController.fallback);
  });

  test('couleur extraite appliquée', () async {
    final controller = build();

    final update = controller.updateFor(songA);
    loads[songA.path]!.complete(bytesA);
    await update;

    expect(controller.value, red);
  });

  test('sans pochette ou octets trop courts : fallback', () async {
    final controller = build()..value = red;

    final noArtwork = controller.updateFor(songA);
    loads[songA.path]!.complete(null);
    await noArtwork;
    expect(controller.value, DominantColorController.fallback);

    controller.value = red;
    final tooShort = controller.updateFor(songB);
    loads[songB.path]!.complete(Uint8List.fromList([1, 2]));
    await tooShort;
    expect(controller.value, DominantColorController.fallback);
  });

  test('extraction sans résultat : fallback', () async {
    final controller = build(extract: (_) async => null)..value = red;

    final update = controller.updateFor(songA);
    loads[songA.path]!.complete(bytesA);
    await update;

    expect(controller.value, DominantColorController.fallback);
  });

  test('morceau null : fallback', () async {
    final controller = build()..value = red;

    await controller.updateFor(null);

    expect(controller.value, DominantColorController.fallback);
  });

  test('jeton obsolète : le résultat lent de A est ignoré après B', () async {
    final controller = build();

    final updateA = controller.updateFor(songA);
    final updateB = controller.updateFor(songB);
    loads[songB.path]!.complete(bytesB);
    await updateB;
    expect(controller.value, blue);

    loads[songA.path]!.complete(bytesA);
    await updateA;

    expect(controller.value, blue);
  });

  test('B sans pochette : le résultat tardif de A ne l\'écrase pas', () async {
    final controller = build();

    final updateA = controller.updateFor(songA);
    final updateB = controller.updateFor(songB);
    loads[songB.path]!.complete(null);
    await updateB;
    loads[songA.path]!.complete(bytesA);
    await updateA;

    expect(controller.value, DominantColorController.fallback);
  });

  test(
    'plusieurs changements rapides : seule la dernière piste compte',
    () async {
      final controller = build();
      final songs = [for (var i = 0; i < 10; i++) buildSong(path: '/m/$i.mp3')];

      final updates = [for (final song in songs) controller.updateFor(song)];
      for (var i = songs.length - 1; i >= 0; i--) {
        loads[songs[i].path]!.complete(i == 9 ? bytesB : bytesA);
      }
      await Future.wait(updates);

      expect(controller.value, blue);
    },
  );

  test('dispose pendant une demande : aucune écriture ni erreur', () async {
    final controller = build();

    final update = controller.updateFor(songA);
    controller.dispose();
    loads[songA.path]!.complete(bytesA);

    await expectLater(update, completes);
  });

  test('délai de 2 s dépassé : fallback, résultat tardif ignoré', () {
    fakeAsync((async) {
      final slow = Completer<Uint8List?>();
      final controller = DominantColorController(
        loadBytes: (_) => slow.future,
        extract: extractByTag,
      )..value = blue;

      controller.updateFor(songA);
      async.elapse(const Duration(milliseconds: 1999));
      expect(controller.value, blue);

      async.elapse(const Duration(milliseconds: 2));
      expect(controller.value, DominantColorController.fallback);

      controller.value = blue;
      slow.complete(bytesA);
      async.flushMicrotasks();
      expect(controller.value, blue);
    });
  });

  test('même morceau demandé deux fois : le délai de la première demande '
      "n'écrase pas la seconde", () {
    fakeAsync((async) {
      final slow = Completer<Uint8List?>();
      var calls = 0;
      final controller = DominantColorController(
        loadBytes: (_) => ++calls == 1 ? slow.future : Future.value(bytesA),
        extract: extractByTag,
      );

      controller.updateFor(songA);
      async.elapse(const Duration(milliseconds: 500));
      controller.updateFor(songA);
      async.flushMicrotasks();
      expect(controller.value, red);

      async.elapse(const Duration(seconds: 3));

      expect(controller.value, red);
    });
  });

  test('résultat avant le délai : couleur appliquée', () {
    fakeAsync((async) {
      final slow = Completer<Uint8List?>();
      final controller = DominantColorController(
        loadBytes: (_) => slow.future,
        extract: extractByTag,
      );

      controller.updateFor(songA);
      async.elapse(const Duration(milliseconds: 1500));
      slow.complete(bytesA);
      async.flushMicrotasks();

      expect(controller.value, red);
    });
  });

  test('chargement en erreur : fallback', () async {
    final controller = DominantColorController(
      loadBytes: (_) async => throw StateError('boom'),
      extract: extractByTag,
    )..value = blue;

    await controller.updateFor(songA);

    expect(controller.value, DominantColorController.fallback);
  });
}
