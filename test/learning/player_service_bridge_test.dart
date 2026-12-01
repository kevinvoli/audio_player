import 'dart:async';

import 'package:audio_player/learning/bridge/learning_player_bridge.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../factories/song_factory.dart';
import '../helpers/player_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PlayerHarness h;
  late StreamController<Duration> positions;
  late PlayerServiceBridge bridge;

  setUpAll(registerAudioFallbacks);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    h = PlayerHarness();
    positions = StreamController<Duration>.broadcast();
    when(() => h.player.positionStream).thenAnswer((_) => positions.stream);
    bridge = PlayerServiceBridge(h.service);
  });

  tearDown(() async {
    await positions.close();
    await h.dispose();
  });

  test('positionStream transmet les positions du player', () async {
    final received = <Duration>[];
    final sub = bridge.positionStream.listen(received.add);
    positions
      ..add(const Duration(seconds: 1))
      ..add(const Duration(seconds: 2));
    await pumpEventQueue();
    await sub.cancel();
    expect(received, [const Duration(seconds: 1), const Duration(seconds: 2)]);
  });

  test('duration et speed lus depuis le player', () {
    when(() => h.player.duration).thenReturn(const Duration(minutes: 3));
    when(() => h.player.speed).thenReturn(0.75);
    expect(bridge.duration, const Duration(minutes: 3));
    expect(bridge.speed, 0.75);
    when(() => h.player.duration).thenReturn(null);
    expect(bridge.duration, isNull);
  });

  test('seek délégué au player', () async {
    await bridge.seek(const Duration(seconds: 12));
    verify(() => h.player.seek(const Duration(seconds: 12))).called(1);
  });

  test('setSpeed délégué au player', () async {
    await bridge.setSpeed(1.5);
    verify(() => h.player.setSpeed(1.5)).called(1);
  });

  group('play / pause', () {
    test('play lance la lecture si le player est à l\'arrêt', () async {
      when(() => h.player.playing).thenReturn(false);
      await bridge.play();
      await pumpEventQueue();
      verify(() => h.player.play()).called(1);
    });

    test('play sans effet si le player lit déjà', () async {
      when(() => h.player.playing).thenReturn(true);
      await bridge.play();
      await pumpEventQueue();
      verifyNever(() => h.player.play());
      verifyNever(() => h.player.pause());
    });

    test('pause met en pause si le player lit', () async {
      when(() => h.player.playing).thenReturn(true);
      await bridge.pause();
      verify(() => h.player.pause()).called(1);
    });

    test('pause sans effet si le player est à l\'arrêt', () async {
      when(() => h.player.playing).thenReturn(false);
      await bridge.pause();
      verifyNever(() => h.player.pause());
    });

    test('play passe par la gestion du premier play', () async {
      var firstPlays = 0;
      final hh = PlayerHarness(
        onFirstPlay: () async {
          firstPlays++;
        },
      );
      addTearDown(hh.dispose);
      final b = PlayerServiceBridge(hh.service);
      await b.play();
      await pumpEventQueue();
      expect(firstPlays, 1);
    });
  });

  group('boucle A-B', () {
    test('abLoop exposé et clearAbLoop efface', () {
      final loop = bridge.abLoop;
      expect(loop.value, isNull);
      h.service.abLoop.setStart(const Duration(seconds: 5));
      h.service.abLoop.setEnd(const Duration(seconds: 9));
      expect(loop.value?.start, const Duration(seconds: 5));
      expect(loop.value?.end, const Duration(seconds: 9));
      bridge.clearAbLoop();
      expect(loop.value, isNull);
    });

    test('la boucle est celle du service', () {
      expect(bridge.abLoop, same(h.service.abLoop.loop));
    });
  });

  group('currentSong / currentSongStream', () {
    test('currentSong nul sans file', () {
      expect(bridge.currentSong, isNull);
    });

    test('émet le morceau courant après loadQueue + emitSequence', () async {
      final songs = buildSongs(3);
      await h.service.loadQueue(songs, initialIndex: 1);
      final received = <Song?>[];
      final sub = bridge.currentSongStream.listen(received.add);
      await pumpEventQueue();
      final sequence = fakeSequence(3);
      h.emitSequence(sequence, 1);
      await pumpEventQueue();
      expect(bridge.currentSong, same(songs[1]));
      expect(received, [same(songs[1])]);

      h.emitSequence(sequence, 2);
      await pumpEventQueue();
      await sub.cancel();
      expect(received.last, same(songs[2]));
      expect(bridge.currentSong, same(songs[2]));
    });

    test('supprime les doublons consécutifs', () async {
      final songs = buildSongs(2);
      await h.service.loadQueue(songs);
      final received = <Song?>[];
      final sub = bridge.currentSongStream.listen(received.add);
      await pumpEventQueue();
      final sequence = fakeSequence(2);
      h.emitSequence(sequence, 0);
      h.emitSequence(sequence, null);
      h.emitSequence(sequence, 0);
      await pumpEventQueue();
      await sub.cancel();
      expect(received, [same(songs[0])]);
    });

    test('A, B, A : seuls les doublons consécutifs sont supprimés', () async {
      final songs = buildSongs(2);
      await h.service.loadQueue(songs);
      final received = <Song?>[];
      final sub = bridge.currentSongStream.listen(received.add);
      await pumpEventQueue();
      final sequence = fakeSequence(2);
      for (final index in [0, 1, 1, 0]) {
        h.emitSequence(sequence, index);
        await pumpEventQueue();
      }
      await sub.cancel();
      expect(received, [same(songs[0]), same(songs[1]), same(songs[0])]);
    });

    test('un abonné tardif reçoit le morceau courant', () async {
      final songs = buildSongs(2);
      await h.service.loadQueue(songs, initialIndex: 1);
      final first = <Song?>[];
      final subA = bridge.currentSongStream.listen(first.add);
      await pumpEventQueue();
      h.emitSequence(fakeSequence(2), 1);
      await pumpEventQueue();

      final lateReceived = <Song?>[];
      final subB = bridge.currentSongStream.listen(lateReceived.add);
      await pumpEventQueue();
      await subA.cancel();
      await subB.cancel();
      expect(first, [same(songs[1])]);
      expect(lateReceived, [same(songs[1])]);
    });

    test('nouvelle file au même index : réémet le nouveau morceau', () async {
      await h.service.loadQueue([
        buildSong(path: '/musique/s0.mp3'),
        buildSong(path: '/musique/s1.mp3'),
      ]);
      final received = <Song?>[];
      final sub = bridge.currentSongStream.listen(received.add);
      await pumpEventQueue();
      h.emitSequence(fakeSequence(2), 0);
      await pumpEventQueue();
      expect(received.map((s) => s?.path), ['/musique/s0.mp3']);

      await h.service.loadQueue([
        buildSong(path: '/x/n0.mp3'),
        buildSong(path: '/x/n1.mp3'),
      ]);
      h.emitSequence(fakeSequence(2), 0);
      await pumpEventQueue();
      await sub.cancel();
      expect(received.map((s) => s?.path), ['/musique/s0.mp3', '/x/n0.mp3']);
      expect(bridge.currentSong?.path, '/x/n0.mp3');
    });

    test('annulation : le listener de la file est retiré', () async {
      await h.service.loadQueue(buildSongs(2));
      final received = <Song?>[];
      final sub = bridge.currentSongStream.listen(received.add);
      await pumpEventQueue();
      await sub.cancel();
      await h.service.loadQueue([buildSong(path: '/x/n0.mp3')]);
      await pumpEventQueue();
      expect(received.map((s) => s?.path), ['/musique/s0.mp3']);
    });

    test('même instance de flux à chaque lecture', () {
      expect(bridge.currentSongStream, same(bridge.currentSongStream));
    });

    test("émet immédiatement le morceau courant à l'abonnement", () async {
      final songs = buildSongs(3);
      await h.service.loadQueue(songs, initialIndex: 2);
      final received = <Song?>[];
      final sub = bridge.currentSongStream.listen(received.add);
      await pumpEventQueue();
      expect(received, [same(songs[2])]);
      h.emitSequence(fakeSequence(3), 2);
      await pumpEventQueue();
      await sub.cancel();
      expect(received, [same(songs[2])]);
    });

    test('file vidée : émet null après un morceau', () async {
      await h.service.loadQueue(buildSongs(1));
      final received = <Song?>[];
      final sub = bridge.currentSongStream.listen(received.add);
      await pumpEventQueue();
      expect(await h.service.removeAt(0), isTrue);
      await pumpEventQueue();
      await sub.cancel();
      expect(received.map((s) => s?.path), ['/musique/s0.mp3', null]);
    });

    test('sans file : aucun morceau, flux silencieux', () async {
      final received = <Song?>[];
      final sub = bridge.currentSongStream.listen(received.add);
      await pumpEventQueue();
      await sub.cancel();
      expect(received, isEmpty);
      expect(bridge.currentSong, isNull);
    });
  });

  test('constructeur sans argument : utilise PlayerService()', () {
    PlayerService.debugOverride = h.service;
    addTearDown(() => PlayerService.debugOverride = null);
    when(() => h.player.speed).thenReturn(1.25);
    final defaultBridge = PlayerServiceBridge();
    expect(defaultBridge.speed, 1.25);
    expect(defaultBridge.abLoop, same(h.service.abLoop.loop));
  });

  group('cas limites', () {
    Future<void> loadThree() async {
      await h.service.loadQueue(buildSongs(3), initialIndex: 2);
      clearInteractions(h.player);
    }

    test('play relance le morceau courant terminé (index 2)', () async {
      await loadThree();
      when(() => h.player.playing).thenReturn(false);
      when(
        () => h.player.processingState,
      ).thenReturn(ProcessingState.completed);
      await bridge.play();
      await pumpEventQueue();
      verifyInOrder([
        () => h.player.seek(Duration.zero, index: 2),
        () => h.player.play(),
      ]);
      verifyNever(() => h.player.seek(Duration.zero, index: 0));
    });

    test(
      'play relance un morceau terminé même si playing reste vrai',
      () async {
        await loadThree();
        when(() => h.player.playing).thenReturn(true);
        when(
          () => h.player.processingState,
        ).thenReturn(ProcessingState.completed);
        await bridge.play();
        await pumpEventQueue();
        verifyInOrder([
          () => h.player.seek(Duration.zero, index: 2),
          () => h.player.play(),
        ]);
      },
    );

    void stubCompleted({Duration? position, Duration? duration}) {
      when(() => h.player.playing).thenReturn(false);
      when(
        () => h.player.processingState,
      ).thenReturn(ProcessingState.completed);
      when(() => h.player.position).thenReturn(position ?? Duration.zero);
      when(() => h.player.duration).thenReturn(duration);
    }

    test('play terminé : rétablit la position demandée', () async {
      await loadThree();
      stubCompleted(
        position: const Duration(seconds: 30),
        duration: const Duration(minutes: 3),
      );
      await bridge.play();
      await pumpEventQueue();
      verifyInOrder([
        () => h.player.seek(Duration.zero, index: 2),
        () => h.player.play(),
        () => h.player.seek(const Duration(seconds: 30)),
      ]);
    });

    test('play terminé : position égale à la durée, pas de re-seek', () async {
      await loadThree();
      stubCompleted(
        position: const Duration(minutes: 3),
        duration: const Duration(minutes: 3),
      );
      await bridge.play();
      await pumpEventQueue();
      verify(() => h.player.seek(Duration.zero, index: 2)).called(1);
      verifyNever(() => h.player.seek(const Duration(minutes: 3)));
    });

    test('play terminé : position nulle, pas de re-seek', () async {
      await loadThree();
      stubCompleted(duration: const Duration(minutes: 3));
      await bridge.play();
      await pumpEventQueue();
      verifyNever(() => h.player.seek(any()));
    });

    test('play terminé : durée inconnue, la position est rétablie', () async {
      await loadThree();
      stubCompleted(position: const Duration(seconds: 5));
      await bridge.play();
      await pumpEventQueue();
      verify(() => h.player.seek(const Duration(seconds: 5))).called(1);
    });

    test('play terminé : conserve la gestion du premier play', () async {
      var firstPlays = 0;
      final hh = PlayerHarness(
        onFirstPlay: () async {
          firstPlays++;
        },
      );
      addTearDown(hh.dispose);
      await hh.service.loadQueue(buildSongs(2), initialIndex: 1);
      when(
        () => hh.player.processingState,
      ).thenReturn(ProcessingState.completed);
      await PlayerServiceBridge(hh.service).play();
      await pumpEventQueue();
      expect(firstPlays, 1);
    });

    test('clearAbLoop sans boucle : sans effet ni erreur', () {
      var notifications = 0;
      bridge.abLoop.addListener(() => notifications++);
      expect(bridge.clearAbLoop, returnsNormally);
      expect(bridge.abLoop.value, isNull);
      expect(notifications, 0);
    });

    test('clearAbLoop notifie les écouteurs une seule fois', () {
      h.service.abLoop.setStart(const Duration(seconds: 1));
      h.service.abLoop.setEnd(const Duration(seconds: 2));
      var notifications = 0;
      bridge.abLoop.addListener(() => notifications++);
      bridge.clearAbLoop();
      bridge.clearAbLoop();
      expect(notifications, 1);
    });

    test('play puis pause : une seule commande par transition', () async {
      var playing = false;
      when(() => h.player.playing).thenAnswer((_) => playing);
      when(() => h.player.play()).thenAnswer((_) async => playing = true);
      when(() => h.player.pause()).thenAnswer((_) async => playing = false);
      await bridge.play();
      await bridge.play();
      await pumpEventQueue();
      await bridge.pause();
      await bridge.pause();
      verify(() => h.player.play()).called(1);
      verify(() => h.player.pause()).called(1);
    });
  });

  group('playing / playingStream', () {
    test('playing lu depuis le player', () {
      when(() => h.player.playing).thenReturn(true);
      expect(bridge.playing, isTrue);
      when(() => h.player.playing).thenReturn(false);
      expect(bridge.playing, isFalse);
    });

    test('playingStream transmet les états du player', () async {
      final controller = StreamController<bool>();
      addTearDown(controller.close);
      when(() => h.player.playingStream).thenAnswer((_) => controller.stream);
      final received = <bool>[];
      final sub = bridge.playingStream.listen(received.add);
      controller
        ..add(true)
        ..add(false);
      await pumpEventQueue();
      await sub.cancel();
      expect(received, [true, false]);
    });
  });

  group('load', () {
    test('même morceau : seek à la position, sans recharger', () async {
      final songs = buildSongs(2);
      await h.service.loadQueue(songs, initialIndex: 1);
      clearInteractions(h.player);
      await bridge.load(
        buildSong(path: '/musique/s1.mp3'),
        position: const Duration(seconds: 30),
      );
      verify(() => h.player.seek(const Duration(seconds: 30))).called(1);
      verifyNever(
        () => h.player.setAudioSources(
          any(),
          initialIndex: any(named: 'initialIndex'),
          initialPosition: any(named: 'initialPosition'),
          shuffleOrder: any(named: 'shuffleOrder'),
        ),
      );
    });

    test("autre morceau : file d'un morceau à la position", () async {
      await h.service.loadQueue(buildSongs(2));
      await bridge.load(
        buildSong(path: '/x/autre.mp3'),
        position: const Duration(seconds: 12),
      );
      expect(h.service.queue.value.map((s) => s.path), ['/x/autre.mp3']);
      expect(bridge.currentSong?.path, '/x/autre.mp3');
      verify(
        () => h.player.setAudioSources(
          any(),
          initialIndex: 0,
          initialPosition: const Duration(seconds: 12),
          shuffleOrder: any(named: 'shuffleOrder'),
        ),
      ).called(1);
    });

    test('sans file : charge le morceau depuis le début', () async {
      await bridge.load(buildSong(path: '/x/a.mp3'));
      expect(bridge.currentSong?.path, '/x/a.mp3');
      verify(
        () => h.player.setAudioSources(
          any(),
          initialIndex: 0,
          initialPosition: Duration.zero,
          shuffleOrder: any(named: 'shuffleOrder'),
        ),
      ).called(1);
    });
  });

  test('pont sans service explicite : debugOverride posé après coup', () {
    final lazy = PlayerServiceBridge();
    PlayerService.debugOverride = h.service;
    addTearDown(() => PlayerService.debugOverride = null);
    when(() => h.player.speed).thenReturn(1.75);
    expect(lazy.speed, 1.75);
  });
}
