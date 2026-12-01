import 'dart:async';

import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/persistence_service.dart';
import 'package:audio_player/utils/playback_logic.dart';
import 'package:audio_player/services/player_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../factories/song_factory.dart';
import '../helpers/player_harness.dart';
import '../helpers/shuffle_simulator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PlayerHarness h;

  setUpAll(registerAudioFallbacks);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    h = PlayerHarness();
  });

  tearDown(() => h.dispose());

  List<String> paths(List<Song> songs) => songs.map((s) => s.path).toList();

  VerificationResult verifySetAudioSources(
    PlayerHarness harness, {
    int? initialIndex,
    Duration? initialPosition,
  }) => verify(
    () => harness.player.setAudioSources(
      any(),
      initialIndex: initialIndex ?? any(named: 'initialIndex'),
      initialPosition: initialPosition ?? any(named: 'initialPosition'),
      shuffleOrder: any(named: 'shuffleOrder'),
    ),
  );

  void stubSetAudioSourcesThrows(PlayerHarness harness, Object error) {
    when(
      () => harness.player.setAudioSources(
        any(),
        initialIndex: any(named: 'initialIndex'),
        initialPosition: any(named: 'initialPosition'),
        shuffleOrder: any(named: 'shuffleOrder'),
      ),
    ).thenAnswer((_) => Future<Duration?>.error(error));
  }

  Future<List<Song>> loaded(int count, {int index = 0}) async {
    final songs = buildSongs(count);
    await h.service.loadQueue(songs, initialIndex: index);
    clearInteractions(h.player);
    return songs;
  }

  Future<SessionSnapshot?> savedSession() => PersistenceService.loadSession();

  Future<List<String>> savedPaths() async =>
      (await savedSession())?.paths ?? const [];

  Future<int> savedIndex() async => (await savedSession())?.currentIndex ?? 0;

  Future<String?> savedPath() async => (await savedSession())?.currentPath;

  Future<Duration> savedPosition() async =>
      Duration(milliseconds: (await savedSession())?.positionMs ?? 0);

  Future<void> seedPosition(Duration position) =>
      PersistenceService.saveSession(
        SessionSnapshot(
          paths: const ['/seed.mp3'],
          positionMs: position.inMilliseconds,
        ),
      );

  Future<void> expectPersisted(
    List<Song> songs, {
    required int index,
    Duration? position,
  }) async {
    expect(await savedPaths(), paths(songs));
    expect(await savedIndex(), index);
    expect(await savedPath(), songs[index].path);
    if (position != null) {
      expect(await savedPosition(), position);
    }
  }

  final newSong = buildSong(path: '/musique/nouveau.mp3', title: 'Nouveau');

  late ShuffleSimulator sim;

  Future<List<Song>> loadedShuffled(
    int count, {
    int index = 0,
    List<int>? order,
  }) {
    sim = ShuffleSimulator(h, enabled: true)..nextOrder = order;
    return loaded(count, index: index);
  }

  List<Song> moved(List<Song> songs, int from, int to) {
    final copy = List<Song>.of(songs);
    copy.insert(to, copy.removeAt(from));
    return copy;
  }

  void verifyPlayerQueueUntouched() {
    verifyNever(() => h.player.insertAudioSource(any(), any()));
    verifyNever(() => h.player.moveAudioSource(any(), any()));
    verifyNever(() => h.player.removeAudioSourceAt(any()));
    verifyNever(() => h.player.shuffle());
  }

  void expectOrderPushed(PlayerService service, ShuffleSimulator simulator) {
    expect(simulator.indices, service.playOrder.value);
    expect(simulator.hasStaleRequest(service.playOrder.value), isFalse);
  }

  List<Song> inPlayOrder() => [
    for (final index in h.service.playOrder.value) h.service.queue.value[index],
  ];

  Future<void> expectSessionMirrorsService({required bool shuffled}) async {
    final session = await savedSession();
    expect(session?.paths, paths(h.service.queue.value));
    expect(session?.currentPath, h.service.currentSong?.path);
    expect(session?.currentIndex, h.service.currentIndex);
    expect(session?.shuffle, shuffled);
    expect(
      session?.shuffleOrder,
      shuffled ? h.service.playOrder.value : isNull,
    );
  }

  group('état initial', () {
    test('file vide, index 0, aucun morceau courant', () {
      expect(h.service.queue.value, isEmpty);
      expect(h.service.isRestoring.value, isFalse);
      expect(h.service.currentIndex, 0);
      expect(h.service.currentSong, isNull);
    });
  });

  group('loadQueue', () {
    test('liste vide : aucun effet', () async {
      await h.service.loadQueue(const []);
      verifyNever(() => h.player.pause());
      verifyNever(
        () => h.player.setAudioSources(
          any(),
          initialIndex: any(named: 'initialIndex'),
          initialPosition: any(named: 'initialPosition'),
          shuffleOrder: any(named: 'shuffleOrder'),
        ),
      );
      expect(h.service.queue.value, isEmpty);
    });

    test('sans autoplay : pause avant setAudioSources, pas de play, état + '
        'persistance alignés', () async {
      final songs = buildSongs(3);
      await h.service.loadQueue(
        songs,
        initialIndex: 1,
        initialPosition: const Duration(seconds: 42),
      );
      await pumpEventQueue();

      verifyInOrder([
        () => h.player.pause(),
        () => h.player.setAudioSources(
          any(),
          initialIndex: 1,
          initialPosition: const Duration(seconds: 42),
          shuffleOrder: any(named: 'shuffleOrder'),
        ),
      ]);
      verifyNever(() => h.player.play());
      expect(h.service.queue.value, songs);
      expect(h.service.currentIndex, 1);
      expect(h.service.currentSong, songs[1]);
      await expectPersisted(
        songs,
        index: 1,
        position: const Duration(seconds: 42),
      );
    });

    test('les sources envoyées au player suivent les chemins', () async {
      final songs = buildSongs(2);
      await h.service.loadQueue(songs);
      final sources =
          verify(
                () => h.player.setAudioSources(
                  captureAny(),
                  initialIndex: any(named: 'initialIndex'),
                  initialPosition: any(named: 'initialPosition'),
                  shuffleOrder: any(named: 'shuffleOrder'),
                ),
              ).captured.single
              as List<AudioSource>;
      expect(
        sources.cast<UriAudioSource>().map((s) => s.uri).toList(),
        songs.map((s) => Uri.file(s.path)).toList(),
      );
    });

    test('initialIndex hors bornes : borné à la file', () async {
      final songs = buildSongs(3);
      await h.service.loadQueue(songs, initialIndex: 99);
      expect(h.service.currentIndex, 2);
      verifySetAudioSources(h, initialIndex: 2);

      await h.service.loadQueue(songs, initialIndex: -5);
      expect(h.service.currentIndex, 0);
    });

    test('la file exposée est non modifiable et copiée', () async {
      final songs = buildSongs(2);
      await h.service.loadQueue(songs);
      expect(
        () => h.service.queue.value.add(buildSong()),
        throwsUnsupportedError,
      );
      songs.add(buildSong(path: '/x.mp3'));
      expect(h.service.queue.value, hasLength(2));
    });

    test('autoplay : pas de pause, play lancé sans être attendu (play ne rend '
        "la main qu'à la pause)", () async {
      when(() => h.player.play()).thenAnswer((_) => Completer<void>().future);

      await h.service.loadQueue(buildSongs(2), autoplay: true);

      verifyNever(() => h.player.pause());
      verify(() => h.player.play()).called(1);
    });

    test('une erreur de play() en autoplay est absorbée', () async {
      when(
        () => h.player.play(),
      ).thenAnswer((_) => Future<void>.error(playerException()));

      await h.service.loadQueue(buildSongs(2), autoplay: true);
      await pumpEventQueue();

      verify(() => h.player.play()).called(1);
    });

    test(
      'PlayerInterruptedException : ignorée, état et persistance inchangés',
      () async {
        final before = await loaded(2, index: 1);
        stubSetAudioSourcesThrows(h, PlayerInterruptedException('remplacé'));

        await h.service.loadQueue(buildSongs(4), autoplay: true);

        expect(h.service.queue.value, before);
        expect(h.service.currentIndex, 1);
        await expectPersisted(before, index: 1);
        verifyNever(() => h.player.play());
      },
    );

    test(
      'PlayerException : file/index/persistance alignés, relancée, pas de play',
      () async {
        final songs = buildSongs(3);
        stubSetAudioSourcesThrows(h, playerException());

        await expectLater(
          h.service.loadQueue(
            songs,
            initialIndex: 2,
            initialPosition: const Duration(seconds: 7),
            autoplay: true,
          ),
          throwsA(isA<PlayerException>()),
        );

        expect(h.service.queue.value, songs);
        expect(h.service.currentIndex, 2);
        await expectPersisted(
          songs,
          index: 2,
          position: const Duration(seconds: 7),
        );
        verifyNever(() => h.player.play());
      },
    );

    test("autre exception : relancée sans modifier l'état", () async {
      stubSetAudioSourcesThrows(h, platformException());
      await expectLater(
        h.service.loadQueue(buildSongs(2)),
        throwsA(isA<Exception>()),
      );
      expect(h.service.queue.value, isEmpty);
      expect(await savedPaths(), isEmpty);
    });

    test('efface la boucle A-B', () async {
      await loaded(2);
      h.service.abLoop.setStart(const Duration(seconds: 1));
      expect(h.service.abLoop.loop.value, isNotNull);

      await h.service.loadQueue(buildSongs(2));

      expect(h.service.abLoop.loop.value, isNull);
    });

    test('idempotent : un second appel identique donne le même état', () async {
      final songs = buildSongs(3);
      await h.service.loadQueue(songs, initialIndex: 1);
      await h.service.loadQueue(songs, initialIndex: 1);

      expect(h.service.queue.value, songs);
      expect(h.service.currentIndex, 1);
      await expectPersisted(songs, index: 1, position: Duration.zero);
    });

    test(
      'la position persistée est remise à zéro sans initialPosition',
      () async {
        await seedPosition(const Duration(seconds: 99));
        await h.service.loadQueue(buildSongs(2));
        expect(await savedPosition(), Duration.zero);
      },
    );
  });

  group('MediaItem et pochettes', () {
    Uri artFor(Song s) => Uri.file('/cache/${s.title}.jpg');

    List<MediaItem> tagsOf(List<AudioSource> sources) =>
        sources.cast<UriAudioSource>().map((s) => s.tag as MediaItem).toList();

    test(
      'loadQueue : chaque source porte un MediaItem avec sa pochette',
      () async {
        final hh = PlayerHarness(resolveArtwork: (s) async => artFor(s));
        addTearDown(hh.dispose);
        final songs = buildSongs(2);

        await hh.service.loadQueue(songs);

        final sources =
            verify(
                  () => hh.player.setAudioSources(
                    captureAny(),
                    initialIndex: any(named: 'initialIndex'),
                    initialPosition: any(named: 'initialPosition'),
                    shuffleOrder: any(named: 'shuffleOrder'),
                  ),
                ).captured.single
                as List<AudioSource>;
        final tags = tagsOf(sources);
        expect(tags.map((t) => t.id), paths(songs));
        expect(tags.map((t) => t.title), ['Titre 0', 'Titre 1']);
        expect(tags.map((t) => t.artUri), songs.map(artFor));
      },
    );

    test('insertAt : la source insérée porte son MediaItem', () async {
      final hh = PlayerHarness(resolveArtwork: (s) async => artFor(s));
      addTearDown(hh.dispose);
      await hh.service.loadQueue(buildSongs(2));
      clearInteractions(hh.player);
      final extra = buildSong(path: '/musique/x.mp3', title: 'Extra');

      expect(await hh.service.insertAt(1, extra), isTrue);

      final source =
          verify(
                () => hh.player.insertAudioSource(1, captureAny()),
              ).captured.single
              as UriAudioSource;
      expect((source.tag as MediaItem).artUri, artFor(extra));
    });

    test(
      'loadQueue dépassé pendant la préparation : le dernier appel gagne',
      () async {
        final slow = Completer<Uri?>();
        final hh = PlayerHarness(
          resolveArtwork: (s) =>
              s.title == 'lent' ? slow.future : Future.value(),
        );
        addTearDown(hh.dispose);
        final first = [buildSong(path: '/musique/l.mp3', title: 'lent')];
        final second = buildSongs(2);

        final firstLoad = hh.service.loadQueue(first);
        await pumpEventQueue();
        await hh.service.loadQueue(second);
        slow.complete(null);
        await firstLoad;

        verify(
          () => hh.player.setAudioSources(
            any(),
            initialIndex: any(named: 'initialIndex'),
            initialPosition: any(named: 'initialPosition'),
            shuffleOrder: any(named: 'shuffleOrder'),
          ),
        ).called(1);
        expect(hh.service.queue.value, second);
        expect(await savedPaths(), paths(second));
      },
    );

    test(
      'onFirstPlay : appelé une seule fois, même après plusieurs lectures',
      () async {
        var calls = 0;
        final hh = PlayerHarness(onFirstPlay: () async => calls++);
        addTearDown(hh.dispose);

        await hh.service.loadQueue(buildSongs(2), autoplay: true);
        await hh.service.loadQueue(buildSongs(2), autoplay: true);
        await hh.service.togglePlayPause();
        await pumpEventQueue();

        expect(calls, 1);
      },
    );

    test('onFirstPlay en échec : la lecture démarre quand même', () async {
      final hh = PlayerHarness(
        onFirstPlay: () => Future<void>.error(StateError('refus')),
      );
      addTearDown(hh.dispose);

      await hh.service.loadQueue(buildSongs(2), autoplay: true);
      await pumpEventQueue();

      verify(() => hh.player.play()).called(1);
    });
  });

  group('loadQueue dépassé pendant la résolution des pochettes', () {
    late Completer<Uri?> slow;
    late PlayerHarness hh;
    var firstPlays = 0;
    var resolverFails = false;

    List<Song> slowQueue() => [
      buildSong(path: '/musique/lent.mp3', title: 'lent'),
      buildSong(path: '/musique/lent2.mp3', title: 'lent2'),
    ];

    setUp(() {
      slow = Completer<Uri?>();
      firstPlays = 0;
      resolverFails = false;
      hh = PlayerHarness(
        resolveArtwork: (s) {
          if (resolverFails) {
            return Future<Uri?>.error(StateError('cache illisible'));
          }
          return s.title?.startsWith('lent') ?? false
              ? slow.future
              : Future.value();
        },
        onFirstPlay: () async => firstPlays++,
      );
      addTearDown(hh.dispose);
    });

    test(
      'appel abandonné : ni lecture, ni position, ni index persistés',
      () async {
        final abandoned = hh.service.loadQueue(
          slowQueue(),
          initialIndex: 1,
          initialPosition: const Duration(seconds: 42),
          autoplay: true,
        );
        await pumpEventQueue();
        final winner = buildSongs(3);
        await hh.service.loadQueue(winner, initialIndex: 2);
        slow.complete(null);
        await abandoned;
        await pumpEventQueue();

        verifyNever(() => hh.player.play());
        expect(firstPlays, 0);
        expect(hh.service.queue.value, winner);
        expect(hh.service.currentIndex, 2);
        expect(await savedPaths(), paths(winner));
        expect(await savedIndex(), 2);
        expect(await savedPosition(), Duration.zero);
      },
    );

    test('appel abandonné : aucune exception remontée', () async {
      final abandoned = hh.service.loadQueue(slowQueue());
      await pumpEventQueue();
      await hh.service.loadQueue(buildSongs(2));
      slow.complete(null);

      await expectLater(abandoned, completes);
    });

    test('trois appels : seul le dernier atteint le player', () async {
      final a = hh.service.loadQueue(slowQueue());
      await pumpEventQueue();
      final b = hh.service.loadQueue(slowQueue());
      await pumpEventQueue();
      final last = buildSongs(2);
      await hh.service.loadQueue(last);
      slow.complete(null);
      await Future.wait([a, b]);

      verify(
        () => hh.player.setAudioSources(
          any(),
          initialIndex: any(named: 'initialIndex'),
          initialPosition: any(named: 'initialPosition'),
          shuffleOrder: any(named: 'shuffleOrder'),
        ),
      ).called(1);
      expect(hh.service.queue.value, last);
      expect(await savedPaths(), paths(last));
    });

    test('dernier appel lent, précédent rapide : le dernier gagne', () async {
      final fast = buildSongs(2);
      final slowSongs = slowQueue();

      await hh.service.loadQueue(fast);
      final second = hh.service.loadQueue(slowSongs, initialIndex: 1);
      await pumpEventQueue();
      expect(hh.service.queue.value, fast);
      slow.complete(null);
      await second;

      expect(hh.service.queue.value, slowSongs);
      expect(hh.service.currentIndex, 1);
      expect(await savedPaths(), paths(slowSongs));
    });

    test('résolveur en échec : exception remontée, état intact', () async {
      final existing = buildSongs(2);
      await hh.service.loadQueue(existing);
      clearInteractions(hh.player);
      resolverFails = true;

      await expectLater(
        hh.service.loadQueue(slowQueue()),
        throwsA(isA<StateError>()),
      );

      verifyNever(
        () => hh.player.setAudioSources(
          any(),
          initialIndex: any(named: 'initialIndex'),
          initialPosition: any(named: 'initialPosition'),
          shuffleOrder: any(named: 'shuffleOrder'),
        ),
      );
      expect(hh.service.queue.value, existing);
      expect(await savedPaths(), paths(existing));
    });

    test('résolveur en échec : les index émis restent suivis', () async {
      hh.service.stableIndexStream.listen((_) {});
      final songs = buildSongs(3);
      await hh.service.loadQueue(songs);
      resolverFails = true;
      await expectLater(
        hh.service.loadQueue(slowQueue()),
        throwsA(isA<StateError>()),
      );

      hh.emitSequence(fakeSequence(3), 2);
      await pumpEventQueue();

      expect(hh.service.currentSong, songs[2]);
    });

    test('insertAt : résolveur en échec, file inchangée', () async {
      final existing = buildSongs(2);
      await hh.service.loadQueue(existing);
      clearInteractions(hh.player);
      resolverFails = true;

      await expectLater(
        hh.service.insertAt(1, buildSong(title: 'lent')),
        throwsA(isA<StateError>()),
      );

      verifyNever(() => hh.player.insertAudioSource(any(), any()));
      expect(hh.service.queue.value, existing);
      expect(await savedPaths(), paths(existing));
    });
  });

  group('résolution des pochettes par lots', () {
    List<Song> manySongs() => buildSongs(30);

    List<MediaItem> tagsOfCaptured(PlayerHarness hh) {
      final sources =
          verify(
                () => hh.player.setAudioSources(
                  captureAny(),
                  initialIndex: any(named: 'initialIndex'),
                  initialPosition: any(named: 'initialPosition'),
                  shuffleOrder: any(named: 'shuffleOrder'),
                ),
              ).captured.single
              as List<AudioSource>;
      return sources
          .cast<UriAudioSource>()
          .map((s) => s.tag as MediaItem)
          .toList();
    }

    test(
      '30 morceaux : au plus 8 résolutions simultanées, ordre préservé',
      () async {
        var inFlight = 0;
        var peak = 0;
        var calls = 0;
        final hh = PlayerHarness(
          resolveArtwork: (s) async {
            calls++;
            inFlight++;
            if (inFlight > peak) peak = inFlight;
            await Future<void>.delayed(const Duration(milliseconds: 2));
            inFlight--;
            return Uri.file('/cache/${s.title}.jpg');
          },
        );
        addTearDown(hh.dispose);
        final songs = manySongs();

        await hh.service.loadQueue(songs);

        expect(calls, 30);
        expect(peak, 8);
        final tags = tagsOfCaptured(hh);
        expect(tags.map((t) => t.id), paths(songs));
        expect(
          tags.map((t) => t.artUri),
          songs.map((s) => Uri.file('/cache/${s.title}.jpg')),
        );
      },
    );

    test('moins de 8 morceaux : un seul lot, ordre préservé', () async {
      final hh = PlayerHarness(
        resolveArtwork: (s) async {
          await Future<void>.delayed(
            Duration(milliseconds: s.title == 'Titre 0' ? 5 : 0),
          );
          return null;
        },
      );
      addTearDown(hh.dispose);
      final songs = buildSongs(5);

      await hh.service.loadQueue(songs);

      expect(tagsOfCaptured(hh).map((t) => t.id), paths(songs));
    });

    test(
      'abandon entre deux lots : les lots suivants ne sont pas résolus',
      () async {
        final gate = Completer<void>();
        final resolved = <String>[];
        final hh = PlayerHarness(
          resolveArtwork: (s) async {
            resolved.add(s.path);
            if (s.title == 'Titre 0') await gate.future;
            return null;
          },
        );
        addTearDown(hh.dispose);
        final winner = [
          buildSong(path: '/musique/gagnant0.mp3', title: 'gagnant0'),
          buildSong(path: '/musique/gagnant1.mp3', title: 'gagnant1'),
        ];

        final abandoned = hh.service.loadQueue(manySongs());
        await pumpEventQueue();
        await hh.service.loadQueue(winner);
        gate.complete();
        await abandoned;
        await pumpEventQueue();

        expect(
          resolved.where((path) => path.startsWith('/musique/s')),
          paths(manySongs().take(8).toList()),
        );
        verify(
          () => hh.player.setAudioSources(
            any(),
            initialIndex: any(named: 'initialIndex'),
            initialPosition: any(named: 'initialPosition'),
            shuffleOrder: any(named: 'shuffleOrder'),
          ),
        ).called(1);
        expect(hh.service.queue.value, winner);
      },
    );
  });

  group('onFirstPlay', () {
    test('ni chargement sans autoplay ni pause ne le déclenchent', () async {
      var calls = 0;
      final hh = PlayerHarness(onFirstPlay: () async => calls++);
      addTearDown(hh.dispose);
      when(() => hh.player.playing).thenReturn(true);

      await hh.service.loadQueue(buildSongs(2));
      await hh.service.togglePlayPause();
      await pumpEventQueue();

      verify(() => hh.player.pause()).called(greaterThanOrEqualTo(1));
      verifyNever(() => hh.player.play());
      expect(calls, 0);
    });

    test('déclenché par la navigation, une seule fois au total', () async {
      var calls = 0;
      final hh = PlayerHarness(onFirstPlay: () async => calls++);
      addTearDown(hh.dispose);
      await hh.service.loadQueue(buildSongs(3));

      await hh.service.seekToNext();
      await hh.service.seekToIndex(2);
      await hh.service.togglePlayPause();
      await pumpEventQueue();

      expect(calls, 1);
    });

    test('échec : jamais redemandé, la lecture continue', () async {
      var calls = 0;
      final hh = PlayerHarness(
        onFirstPlay: () {
          calls++;
          return Future<void>.error(StateError('refus'));
        },
      );
      addTearDown(hh.dispose);
      await hh.service.loadQueue(buildSongs(3));

      await hh.service.seekToNext();
      await hh.service.seekToNext();
      await pumpEventQueue();

      expect(calls, 1);
      verify(() => hh.player.play()).called(2);
    });

    test(
      'exception synchrone (closure non async) : play() est appelé',
      () async {
        var calls = 0;
        final hh = PlayerHarness(
          onFirstPlay: () {
            calls++;
            throw StateError('refus synchrone');
          },
        );
        addTearDown(hh.dispose);
        await hh.service.loadQueue(buildSongs(2));

        await hh.service.seekToNext();
        await hh.service.seekToNext();
        await pumpEventQueue();

        expect(calls, 1);
        verify(() => hh.player.play()).called(2);
      },
    );

    test('demande qui ne se termine pas : play() n attend pas', () async {
      final never = Completer<void>();
      final hh = PlayerHarness(onFirstPlay: () => never.future);
      addTearDown(hh.dispose);
      await hh.service.loadQueue(buildSongs(2));

      await hh.service.seekToNext();

      verify(() => hh.player.play()).called(1);
    });
  });

  group('queueState', () {
    test('notifie un changement de file et de isRestoring', () async {
      var calls = 0;
      h.service.queueState.addListener(() => calls++);

      await h.service.loadQueue(buildSongs(2));
      expect(calls, 1);

      await h.service.restoreSession();
      expect(calls, 3);
    });
  });

  group('loadQueue en cours', () {
    group("opérations de file pendant l'installation", () {
      late List<Song> old;
      late Completer<Duration?> gate;
      late List<Song> next;
      late Future<void> loading;

      setUp(() async {
        old = await loaded(5, index: 1);
        gate = Completer<Duration?>();
        when(
          () => h.player.setAudioSources(
            any(),
            initialIndex: any(named: 'initialIndex'),
            initialPosition: any(named: 'initialPosition'),
            shuffleOrder: any(named: 'shuffleOrder'),
          ),
        ).thenAnswer((_) => gate.future);
        next = buildSongs(3);
        loading = h.service.loadQueue(next, initialIndex: 2);
        await pumpEventQueue();
      });

      Future<void> finishLoad() async {
        gate.complete(null);
        await loading;
      }

      void expectPlayerUntouched() {
        verifyNever(() => h.player.insertAudioSource(any(), any()));
        verifyNever(() => h.player.moveAudioSource(any(), any()));
        verifyNever(() => h.player.removeAudioSourceAt(any()));
        verifyNever(() => h.player.shuffle());
      }

      test('playNext (absent) : false, rien ne part au player', () async {
        expect(await h.service.playNext(newSong), isFalse);

        expectPlayerUntouched();
        expect(h.service.queue.value, old);
        await finishLoad();
        expect(h.service.queue.value, next);
        expect(h.service.playOrder.value, [0, 1, 2]);
        expect(h.service.currentIndex, 2);
      });

      test('addToQueue (présent) : false, aucun déplacement', () async {
        expect(await h.service.addToQueue(old[0]), isFalse);

        expectPlayerUntouched();
        await finishLoad();
        expect(h.service.queue.value, next);
      });

      test('insertAt : false, rien ne part au player', () async {
        expect(await h.service.insertAt(1, newSong), isFalse);

        expectPlayerUntouched();
        await finishLoad();
        expect(h.service.queue.value, next);
      });

      test('moveInQueue : sans effet', () async {
        await h.service.moveInQueue(0, 3);

        expectPlayerUntouched();
        expect(h.service.queue.value, old);
        await finishLoad();
        expect(h.service.queue.value, next);
        expect(h.service.currentIndex, 2);
      });

      test(
        'removeAt : retrait local seulement, false, rien de sauvé',
        () async {
          await PersistenceService.clear();

          expect(await h.service.removeAt(0), isFalse);

          expectPlayerUntouched();
          expect(h.service.queue.value, old.skip(1));
          expect(h.service.playOrder.value, [0, 1, 2, 3]);
          expect(await savedSession(), isNull);
          await finishLoad();
          expect(h.service.queue.value, next);
          expect(h.service.playOrder.value, [0, 1, 2]);
          expect(h.service.currentIndex, 2);
        },
      );

      test('isLoadingQueue : vrai pendant le chargement seulement', () async {
        expect(h.service.isLoadingQueue.value, isTrue);

        await finishLoad();

        expect(h.service.isLoadingQueue.value, isFalse);
      });

      test('après la fin du chargement, les opérations reprennent', () async {
        await finishLoad();
        clearInteractions(h.player);

        expect(await h.service.playNext(newSong), isTrue);

        verify(() => h.player.insertAudioSource(3, any())).called(1);
        expect(h.service.queue.value, [...next, newSong]);
      });
    });

    test(
      "un index émis avant la fin n'est pas appliqué à l'ancienne file",
      () async {
        final old = await loaded(5);
        h.service.stableIndexStream.listen((_) {});
        final gate = Completer<Duration?>();
        when(
          () => h.player.setAudioSources(
            any(),
            initialIndex: any(named: 'initialIndex'),
            initialPosition: any(named: 'initialPosition'),
            shuffleOrder: any(named: 'shuffleOrder'),
          ),
        ).thenAnswer((_) => gate.future);
        final next = buildSongs(2);

        final future = h.service.loadQueue(next, initialIndex: 1);
        await pumpEventQueue();
        h.emitSequence(fakeSequence(2), 1);
        h.emitSequence(fakeSequence(5), 3);
        await pumpEventQueue();

        expect(h.service.currentIndex, 0);
        expect(h.service.currentSong, old[0]);

        gate.complete(null);
        await future;

        expect(h.service.currentIndex, 1);
        expect(h.service.currentSong, next[1]);
      },
    );

    test('après la fin, les index émis sont de nouveau suivis', () async {
      h.service.stableIndexStream.listen((_) {});
      final songs = await loaded(4);

      h.emitSequence(fakeSequence(4), 2);
      await pumpEventQueue();

      expect(h.service.currentIndex, 2);
      expect(h.service.currentSong, songs[2]);
    });

    test("le drapeau retombe après l'échec d'un chargement", () async {
      h.service.stableIndexStream.listen((_) {});
      stubSetAudioSourcesThrows(h, StateError('x'));
      await expectLater(
        h.service.loadQueue(buildSongs(3)),
        throwsA(isA<StateError>()),
      );
      when(
        () => h.player.setAudioSources(
          any(),
          initialIndex: any(named: 'initialIndex'),
          initialPosition: any(named: 'initialPosition'),
          shuffleOrder: any(named: 'shuffleOrder'),
        ),
      ).thenAnswer((_) async => null);
      final songs = await loaded(3);

      h.emitSequence(fakeSequence(3), 2);
      await pumpEventQueue();

      expect(h.service.currentSong, songs[2]);
    });
  });

  group('restoreSession', () {
    Future<void> seedPrefs(
      List<Song> songs, {
      int index = 0,
      String? path,
      Duration position = Duration.zero,
    }) async {
      await PersistenceService.saveSession(
        SessionSnapshot(
          paths: paths(songs),
          currentPath: path,
          currentIndex: index,
          positionMs: position.inMilliseconds,
        ),
      );
    }

    PlayerHarness harnessWithLoader(
      Future<List<Song>> Function(List<String>) loader,
    ) {
      final harness = PlayerHarness(loadSongs: loader);
      addTearDown(harness.dispose);
      return harness;
    }

    PlayerHarness harnessReturning(List<Song> songs) =>
        harnessWithLoader((_) async => songs);

    test('rien de sauvegardé : loadSongs jamais appelé', () async {
      var called = false;
      final harness = harnessWithLoader((_) async {
        called = true;
        return const [];
      });

      await harness.service.restoreSession();

      expect(called, isFalse);
      expect(harness.service.queue.value, isEmpty);
      expect(harness.service.isRestoring.value, isFalse);
    });

    test(
      'restaure via loadSongs injecté : index par chemin, position, sans play',
      () async {
        final songs = buildSongs(3);
        await seedPrefs(
          songs,
          index: 0,
          path: songs[2].path,
          position: const Duration(seconds: 30),
        );
        List<String>? received;
        final harness = harnessWithLoader((p) async {
          received = p;
          return songs;
        });

        await harness.service.restoreSession();

        expect(received, paths(songs));
        expect(harness.service.queue.value, songs);
        expect(harness.service.currentIndex, 2);
        verifySetAudioSources(
          harness,
          initialIndex: 2,
          initialPosition: const Duration(seconds: 30),
        ).called(1);
        verifyNever(() => harness.player.play());
        expect(harness.service.isRestoring.value, isFalse);
      },
    );

    test('isRestoring vaut true pendant la restauration', () async {
      final songs = buildSongs(2);
      await seedPrefs(songs);
      final gate = Completer<List<Song>>();
      final harness = harnessWithLoader((_) => gate.future);

      final future = harness.service.restoreSession();
      expect(harness.service.isRestoring.value, isTrue);
      gate.complete(songs);
      await future;

      expect(harness.service.isRestoring.value, isFalse);
    });

    test(
      "fichier disparu avant le morceau courant : l'index suit le chemin",
      () async {
        final songs = buildSongs(4);
        await seedPrefs(
          songs,
          index: 3,
          path: songs[3].path,
          position: const Duration(seconds: 10),
        );
        final harness = harnessReturning([songs[1], songs[2], songs[3]]);

        await harness.service.restoreSession();

        expect(harness.service.currentIndex, 2);
        expect(harness.service.currentSong, songs[3]);
        verifySetAudioSources(
          harness,
          initialIndex: 2,
          initialPosition: const Duration(seconds: 10),
        ).called(1);
      },
    );

    test(
      'morceau courant disparu : index sauvegardé borné, position remise à 0',
      () async {
        final songs = buildSongs(3);
        await seedPrefs(
          songs,
          index: 2,
          path: songs[2].path,
          position: const Duration(seconds: 55),
        );
        final harness = harnessReturning([songs[0], songs[1]]);

        await harness.service.restoreSession();

        expect(harness.service.currentIndex, 1);
        verifySetAudioSources(
          harness,
          initialIndex: 1,
          initialPosition: Duration.zero,
        ).called(1);
      },
    );

    test(
      'aucun fichier lisible : persistance effacée, player intact',
      () async {
        await seedPrefs(buildSongs(2));
        final harness = harnessReturning(const []);

        await harness.service.restoreSession();

        expect(await savedPaths(), isEmpty);
        expect(harness.service.queue.value, isEmpty);
        verifyNever(
          () => harness.player.setAudioSources(
            any(),
            initialIndex: any(named: 'initialIndex'),
            initialPosition: any(named: 'initialPosition'),
            shuffleOrder: any(named: 'shuffleOrder'),
          ),
        );
        expect(harness.service.isRestoring.value, isFalse);
      },
    );

    group('PlayerException au chargement', () {
      late List<Song> songs;
      late PlayerHarness harness;

      setUp(() async {
        songs = buildSongs(2);
        await seedPrefs(songs, index: 1, path: songs[1].path);
        harness = harnessReturning(songs);
        stubSetAudioSourcesThrows(harness, playerException());
      });

      test('file vidée, clearAudioSources, persistance effacée', () async {
        await harness.service.restoreSession();

        expect(harness.service.queue.value, isEmpty);
        expect(harness.service.currentIndex, 0);
        expect(harness.service.currentSong, isNull);
        verify(() => harness.player.clearAudioSources()).called(1);
        verifyNever(() => harness.player.stop());
        expect(await savedPaths(), isEmpty);
        expect(await savedIndex(), 0);
        expect(await savedPath(), isNull);
        expect(harness.service.isRestoring.value, isFalse);
      });

      test('repli sur stop si clearAudioSources échoue', () async {
        when(
          () => harness.player.clearAudioSources(),
        ).thenAnswer((_) => Future<void>.error(StateError('x')));

        await harness.service.restoreSession();

        verify(() => harness.player.stop()).called(1);
        expect(harness.service.queue.value, isEmpty);
        expect(await savedPaths(), isEmpty);
      });
    });

    test(
      'PlayerInterruptedException : file vide, persistance conservée',
      () async {
        final songs = buildSongs(2);
        await seedPrefs(songs);
        final harness = harnessReturning(songs);
        stubSetAudioSourcesThrows(harness, PlayerInterruptedException('x'));

        await harness.service.restoreSession();

        expect(harness.service.queue.value, isEmpty);
        expect(await savedPaths(), paths(songs));
        expect(harness.service.isRestoring.value, isFalse);
      },
    );

    test(
      'erreur de loadSongs : absorbée, isRestoring repasse à false',
      () async {
        await seedPrefs(buildSongs(2));
        final harness = harnessWithLoader(
          (_) => Future<List<Song>>.error(StateError('disque')),
        );

        await harness.service.restoreSession();

        expect(harness.service.isRestoring.value, isFalse);
        expect(harness.service.queue.value, isEmpty);
      },
    );

    test('idempotent : restaurer deux fois donne le même état', () async {
      final songs = buildSongs(3);
      await seedPrefs(songs, index: 1, path: songs[1].path);
      final harness = harnessReturning(songs);

      await harness.service.restoreSession();
      await harness.service.restoreSession();

      expect(harness.service.queue.value, songs);
      expect(harness.service.currentIndex, 1);
      expect(await savedPaths(), paths(songs));
      expect(await savedIndex(), 1);
    });

    test(
      "après restauration, un changement d'index de lecture est persisté",
      () async {
        final songs = buildSongs(3);
        await seedPrefs(songs, index: 0, path: songs[0].path);
        final harness = harnessReturning(songs);
        await harness.service.restoreSession();
        await pumpEventQueue();

        final seq = fakeSequence(3);
        harness.emitSequence(seq, 0);
        harness.emitSequence(seq, 2);
        await pumpEventQueue();

        expect(harness.service.currentIndex, 2);
        expect(await savedIndex(), 2);
        expect(await savedPath(), songs[2].path);
      },
    );
  });

  group('removeAt', () {
    test('index hors bornes : aucun effet', () async {
      final songs = await loaded(2);
      await h.service.removeAt(-1);
      await h.service.removeAt(2);
      expect(h.service.queue.value, songs);
      verifyNever(() => h.player.removeAudioSourceAt(any()));
    });

    test('avant la piste courante : index décrémenté, même morceau', () async {
      final songs = await loaded(4, index: 2);
      await h.service.removeAt(0);

      expect(h.service.queue.value, [songs[1], songs[2], songs[3]]);
      expect(h.service.currentIndex, 1);
      expect(h.service.currentSong, songs[2]);
      verify(() => h.player.removeAudioSourceAt(0)).called(1);
      expect(await savedPaths(), [songs[1].path, songs[2].path, songs[3].path]);
      expect(await savedIndex(), 1);
      expect(await savedPath(), songs[2].path);
    });

    test(
      'avant la piste courante : la position persistée est conservée',
      () async {
        await loaded(4, index: 2);
        when(() => h.player.position).thenReturn(const Duration(seconds: 20));
        await h.service.removeAt(0);
        expect(await savedPosition(), const Duration(seconds: 20));
      },
    );

    test('après la piste courante : index inchangé', () async {
      final songs = await loaded(4, index: 1);
      await h.service.removeAt(3);

      expect(h.service.queue.value, [songs[0], songs[1], songs[2]]);
      expect(h.service.currentIndex, 1);
      expect(await savedPath(), songs[1].path);
    });

    test(
      'la piste courante : le suivant devient courant, position remise à 0',
      () async {
        final songs = await loaded(3, index: 1);
        when(() => h.player.position).thenReturn(const Duration(seconds: 20));
        await h.service.removeAt(1);

        expect(h.service.queue.value, [songs[0], songs[2]]);
        expect(h.service.currentIndex, 1);
        expect(h.service.currentSong, songs[2]);
        expect(await savedPath(), songs[2].path);
        expect(await savedPosition(), Duration.zero);
      },
    );

    test('la dernière piste de la file courante : index borné', () async {
      final songs = await loaded(3, index: 2);
      await h.service.removeAt(2);

      expect(h.service.currentIndex, 1);
      expect(h.service.currentSong, songs[1]);
      expect(await savedIndex(), 1);
    });

    test(
      'dernière piste restante : file vide, stop, persistance effacée',
      () async {
        await loaded(1);
        await h.service.removeAt(0);

        expect(h.service.queue.value, isEmpty);
        expect(h.service.currentIndex, 0);
        expect(h.service.currentSong, isNull);
        verifyInOrder([
          () => h.player.removeAudioSourceAt(0),
          () => h.player.stop(),
        ]);
        expect(await savedPaths(), isEmpty);
        expect(await savedPath(), isNull);
        expect(await savedIndex(), 0);
      },
    );

    test(
      "la file locale est à jour avant l'await du player (Dismissible)",
      () async {
        final songs = await loaded(3);
        final gate = Completer<void>();
        when(
          () => h.player.removeAudioSourceAt(any()),
        ).thenAnswer((_) => gate.future);

        final future = h.service.removeAt(1);
        expect(h.service.queue.value, [songs[0], songs[2]]);
        gate.complete();
        await future;
      },
    );

    test(
      'removeAudioSourceAt qui lève : pas de rollback, persisté, silencieux',
      () async {
        final songs = await loaded(3, index: 2);
        when(
          () => h.player.removeAudioSourceAt(any()),
        ).thenAnswer((_) => Future<void>.error(platformException()));

        await h.service.removeAt(0);

        expect(h.service.queue.value, [songs[1], songs[2]]);
        expect(h.service.currentIndex, 1);
        expect(await savedPaths(), [songs[1].path, songs[2].path]);
        expect(await savedIndex(), 1);
      },
    );

    test(
      'removeAudioSourceAt qui lève sur la dernière piste : stop et purge',
      () async {
        await loaded(1);
        when(
          () => h.player.removeAudioSourceAt(any()),
        ).thenAnswer((_) => Future<void>.error(StateError('x')));

        await h.service.removeAt(0);

        expect(h.service.queue.value, isEmpty);
        verify(() => h.player.stop()).called(1);
        expect(await savedPaths(), isEmpty);
      },
    );

    test('un seul appel player par suppression (pas de N+1)', () async {
      await loaded(10, index: 5);
      await h.service.removeAt(2);
      verify(() => h.player.removeAudioSourceAt(any())).called(1);
      verifyNever(
        () => h.player.setAudioSources(
          any(),
          shuffleOrder: any(named: 'shuffleOrder'),
        ),
      );
    });

    test('supprimer la piste courante efface la boucle A-B', () async {
      await loaded(3, index: 1);
      h.service.abLoop.setStart(Duration.zero);
      await h.service.removeAt(1);
      expect(h.service.abLoop.loop.value, isNull);
    });

    test('supprimer une autre piste conserve la boucle A-B', () async {
      await loaded(3, index: 1);
      h.service.abLoop.setStart(Duration.zero);
      await h.service.removeAt(0);
      expect(h.service.abLoop.loop.value, isNotNull);
    });
  });

  group('insertAt', () {
    final extra = buildSong(path: '/musique/extra.mp3', title: 'Extra');

    test('avant la piste courante : index incrémenté, true', () async {
      final songs = await loaded(3, index: 1);

      expect(await h.service.insertAt(0, extra), isTrue);

      expect(h.service.queue.value, [extra, songs[0], songs[1], songs[2]]);
      expect(h.service.currentIndex, 2);
      expect(h.service.currentSong, songs[1]);
      verify(() => h.player.insertAudioSource(0, any())).called(1);
      expect(await savedIndex(), 2);
      expect(await savedPath(), songs[1].path);
      expect((await savedPaths()).first, extra.path);
    });

    test('à la position de la piste courante : index incrémenté', () async {
      final songs = await loaded(3, index: 1);
      await h.service.insertAt(1, extra);
      expect(h.service.currentIndex, 2);
      expect(h.service.currentSong, songs[1]);
    });

    test('après la piste courante : index inchangé', () async {
      final songs = await loaded(3, index: 1);
      await h.service.insertAt(2, extra);
      expect(h.service.currentIndex, 1);
      expect(h.service.queue.value, [songs[0], songs[1], extra, songs[2]]);
    });

    test('position hors bornes : bornée à la file', () async {
      final songs = await loaded(2);
      await h.service.insertAt(99, extra);
      verify(() => h.player.insertAudioSource(2, any())).called(1);
      expect(h.service.queue.value.last, extra);

      await h.service.insertAt(-4, extra);
      verify(() => h.player.insertAudioSource(0, any())).called(1);
      expect(h.service.queue.value.first, extra);
      expect(h.service.queue.value, hasLength(songs.length + 2));
    });

    test(
      'file vide : setAudioSources, morceau courant, position à 0, persisté',
      () async {
        await seedPosition(const Duration(seconds: 9));

        expect(await h.service.insertAt(0, extra), isTrue);

        expect(h.service.queue.value, [extra]);
        expect(h.service.currentIndex, 0);
        verify(
          () => h.player.setAudioSources(
            any(),
            shuffleOrder: any(named: 'shuffleOrder'),
          ),
        ).called(1);
        verifyNever(() => h.player.insertAudioSource(any(), any()));
        await expectPersisted([extra], index: 0, position: Duration.zero);
      },
    );

    group('échec côté player', () {
      final failures = <String, Object>{
        'PlatformException': platformException(),
        'Object quelconque': StateError('x'),
      };

      for (final entry in failures.entries) {
        test('${entry.key} : rollback, false, persistance inchangée', () async {
          final songs = await loaded(3, index: 1);
          final before = h.service.queue.value;
          when(
            () => h.player.insertAudioSource(any(), any()),
          ).thenAnswer((_) => Future<void>.error(entry.value));

          expect(await h.service.insertAt(0, extra), isFalse);

          expect(h.service.queue.value, same(before));
          expect(h.service.currentIndex, 1);
          expect(h.service.currentSong, songs[1]);
          verify(() => h.player.removeAudioSourceAt(0)).called(1);
          expect(await savedPaths(), paths(songs));
          expect(await savedIndex(), 1);
        });
      }

      test(
        'rollback : currentSong cohérent dans un listener de la file',
        () async {
          final songs = await loaded(3, index: 1);
          when(
            () => h.player.insertAudioSource(any(), any()),
          ).thenAnswer((_) => Future<void>.error(StateError('x')));
          final seen = <Song?>[];
          h.service.queue.addListener(() => seen.add(h.service.currentSong));

          expect(await h.service.insertAt(0, extra), isFalse);

          expect(seen, [songs[1], songs[1]]);
        },
      );

      test('le rollback du player qui échoue reste silencieux', () async {
        await loaded(2);
        when(
          () => h.player.insertAudioSource(any(), any()),
        ).thenAnswer((_) => Future<void>.error(StateError('x')));
        when(
          () => h.player.removeAudioSourceAt(any()),
        ).thenAnswer((_) => Future<void>.error(StateError('y')));

        expect(await h.service.insertAt(1, extra), isFalse);
        expect(h.service.queue.value, hasLength(2));
      });

      test('file vide + exception : file vide, false', () async {
        when(
          () => h.player.setAudioSources(
            any(),
            shuffleOrder: any(named: 'shuffleOrder'),
          ),
        ).thenAnswer((_) => Future<Duration?>.error(StateError('x')));

        expect(await h.service.insertAt(0, extra), isFalse);

        expect(h.service.queue.value, isEmpty);
        expect(h.service.currentSong, isNull);
        expect(await savedPaths(), isEmpty);
      });

      test(
        'file vide + PlayerInterruptedException : pas de rollback player, false',
        () async {
          when(
            () => h.player.setAudioSources(
              any(),
              shuffleOrder: any(named: 'shuffleOrder'),
            ),
          ).thenAnswer(
            (_) =>
                Future<Duration?>.error(PlayerInterruptedException('remplacé')),
          );

          expect(await h.service.insertAt(0, extra), isFalse);

          verifyNever(() => h.player.removeAudioSourceAt(any()));
          expect(h.service.queue.value, isEmpty);
          expect(h.service.currentSong, isNull);
        },
      );

      test(
        'file vide + interruption par un loadQueue : état concurrent conservé',
        () async {
          final concurrent = buildSongs(2);
          when(
            () => h.player.setAudioSources(
              any(),
              shuffleOrder: any(named: 'shuffleOrder'),
            ),
          ).thenAnswer((_) async {
            await h.service.loadQueue(concurrent, initialIndex: 1);
            throw PlayerInterruptedException('remplacé');
          });

          expect(await h.service.insertAt(0, extra), isFalse);

          verifyNever(() => h.player.removeAudioSourceAt(any()));
          expect(h.service.queue.value, concurrent);
          expect(h.service.currentIndex, 1);
        },
      );

      test(
        'file vide + PlayerException (source déjà portée) : morceau conservé, true',
        () async {
          when(
            () => h.player.setAudioSources(
              any(),
              shuffleOrder: any(named: 'shuffleOrder'),
            ),
          ).thenAnswer((_) => Future<Duration?>.error(playerException()));

          expect(await h.service.insertAt(0, extra), isTrue);

          expect(h.service.queue.value, [extra]);
          verifyNever(() => h.player.removeAudioSourceAt(any()));
          await expectPersisted([extra], index: 0);
        },
      );
    });
  });

  const shuffledOrder = <int>[3, 0, 2, 4, 1, 9, 8, 7, 6, 5];
  const shuffledCurrent = 2;

  group('playNext', () {
    for (var current = 0; current < 4; current++) {
      test(
        'morceau absent, courant à $current : inséré juste après, true',
        () async {
          final songs = await loaded(4, index: current);

          expect(await h.service.playNext(newSong), isTrue);

          expect(h.service.queue.value, [
            ...songs.take(current + 1),
            newSong,
            ...songs.skip(current + 1),
          ]);
          expect(h.service.currentIndex, current);
          expect(h.service.currentSong, songs[current]);
          expect(h.service.playOrder.value, [0, 1, 2, 3, 4]);
          verify(
            () => h.player.insertAudioSource(current + 1, any()),
          ).called(1);
          verifyNever(() => h.player.moveAudioSource(any(), any()));
          verifyNever(() => h.player.shuffle());
          verifyNever(() => h.player.play());
        },
      );
    }

    final moves = <({int current, int song, int from, int to, int newCurrent})>[
      (current: 1, song: 3, from: 3, to: 2, newCurrent: 1),
      (current: 2, song: 0, from: 0, to: 2, newCurrent: 1),
      (current: 0, song: 3, from: 3, to: 1, newCurrent: 0),
      (current: 3, song: 0, from: 0, to: 3, newCurrent: 2),
      (current: 3, song: 1, from: 1, to: 3, newCurrent: 2),
      (current: 1, song: 0, from: 0, to: 1, newCurrent: 0),
    ];

    for (final move in moves) {
      test('morceau présent (${move.song}, courant ${move.current}) : '
          'déplacé de ${move.from} à ${move.to}', () async {
        final songs = await loaded(4, index: move.current);

        expect(await h.service.playNext(songs[move.song]), isTrue);

        expect(h.service.queue.value, moved(songs, move.from, move.to));
        expect(h.service.currentIndex, move.newCurrent);
        expect(h.service.currentSong, songs[move.current]);
        expect(
          h.service.queue.value[h.service.currentIndex + 1],
          songs[move.song],
        );
        expect(h.service.playOrder.value, [0, 1, 2, 3]);
        verify(() => h.player.moveAudioSource(move.from, move.to)).called(1);
        verifyNever(() => h.player.insertAudioSource(any(), any()));
        verifyNever(() => h.player.shuffle());
      });
    }

    test('morceau courant : false, aucun appel player', () async {
      final songs = await loaded(3, index: 1);
      final before = h.service.queue.value;

      expect(await h.service.playNext(songs[1]), isFalse);

      expect(h.service.queue.value, same(before));
      verifyPlayerQueueUntouched();
      verifyNever(() => h.player.seek(any(), index: any(named: 'index')));
      verifyNever(() => h.player.play());
    });

    test('déjà juste après le courant : true sans appel player', () async {
      final songs = await loaded(4, index: 1);
      final before = h.service.queue.value;

      expect(await h.service.playNext(songs[2]), isTrue);

      expect(h.service.queue.value, same(before));
      verifyPlayerQueueUntouched();
    });

    test(
      'un autre exemplaire du même chemin est retrouvé : pas de doublon',
      () async {
        final songs = await loaded(4, index: 0);
        final sameFile = buildSong(
          path: songs[3].path,
          title: 'Autre instance',
        );

        expect(await h.service.playNext(sameFile), isTrue);

        expect(h.service.queue.value, moved(songs, 3, 1));
        expect(h.service.queue.value, hasLength(4));
        verify(() => h.player.moveAudioSource(3, 1)).called(1);
        verifyNever(() => h.player.insertAudioSource(any(), any()));
      },
    );

    test('un autre exemplaire du morceau courant : false', () async {
      final songs = await loaded(3, index: 1);
      final sameFile = buildSong(path: songs[1].path);

      expect(await h.service.playNext(sameFile), isFalse);

      verifyPlayerQueueUntouched();
    });

    test("deux exemplaires d'un même chemin : l'identité prime", () async {
      final a = buildSong(path: '/musique/dup.mp3', title: 'Dup 1');
      final b = buildSong(path: '/musique/autre.mp3', title: 'Autre');
      final aAgain = buildSong(path: '/musique/dup.mp3', title: 'Dup 2');
      await h.service.loadQueue([a, b, aAgain], initialIndex: 1);
      clearInteractions(h.player);

      expect(await h.service.playNext(aAgain), isTrue);
      verifyPlayerQueueUntouched();

      expect(await h.service.playNext(a), isTrue);
      expect(h.service.queue.value, [b, a, aAgain]);
      verify(() => h.player.moveAudioSource(0, 1)).called(1);
    });

    test('file vide : file à un morceau, courant, sans lecture', () async {
      expect(await h.service.playNext(newSong), isTrue);

      expect(h.service.queue.value, [newSong]);
      expect(h.service.currentIndex, 0);
      expect(h.service.playOrder.value, [0]);
      verify(
        () => h.player.setAudioSources(
          any(),
          shuffleOrder: any(named: 'shuffleOrder'),
        ),
      ).called(1);
      verifyNever(() => h.player.insertAudioSource(any(), any()));
      verifyNever(() => h.player.play());
    });

    test('un seul appel player, aucun rechargement de la file', () async {
      await loaded(10, index: 4);

      await h.service.playNext(newSong);

      verify(() => h.player.insertAudioSource(any(), any())).called(1);
      verifyNever(
        () => h.player.setAudioSources(
          any(),
          initialIndex: any(named: 'initialIndex'),
          initialPosition: any(named: 'initialPosition'),
          shuffleOrder: any(named: 'shuffleOrder'),
        ),
      );
    });

    test('la source insérée porte le chemin du morceau', () async {
      await loaded(2);

      await h.service.playNext(newSong);

      final source =
          verify(
                () => h.player.insertAudioSource(any(), captureAny()),
              ).captured.single
              as UriAudioSource;
      expect(source.uri, Uri.file(newSong.path));
    });
  });

  group('addToQueue', () {
    test('morceau absent : ajouté en fin, true', () async {
      final songs = await loaded(3, index: 1);

      expect(await h.service.addToQueue(newSong), isTrue);

      expect(h.service.queue.value, [...songs, newSong]);
      expect(h.service.currentIndex, 1);
      expect(h.service.playOrder.value, [0, 1, 2, 3]);
      verify(() => h.player.insertAudioSource(3, any())).called(1);
      verifyNever(() => h.player.moveAudioSource(any(), any()));
      verifyNever(() => h.player.play());
    });

    final moves = <({int current, int song, int newCurrent})>[
      (current: 1, song: 0, newCurrent: 0),
      (current: 1, song: 2, newCurrent: 1),
      (current: 3, song: 0, newCurrent: 2),
      (current: 0, song: 2, newCurrent: 0),
    ];

    for (final move in moves) {
      test('morceau présent (${move.song}, courant ${move.current}) : '
          'déplacé en fin', () async {
        final songs = await loaded(4, index: move.current);

        expect(await h.service.addToQueue(songs[move.song]), isTrue);

        expect(h.service.queue.value, moved(songs, move.song, 3));
        expect(h.service.queue.value.last, songs[move.song]);
        expect(h.service.currentIndex, move.newCurrent);
        expect(h.service.currentSong, songs[move.current]);
        verify(() => h.player.moveAudioSource(move.song, 3)).called(1);
        verifyNever(() => h.player.insertAudioSource(any(), any()));
      });
    }

    test('déjà en fin : true sans appel player', () async {
      final songs = await loaded(3, index: 0);
      final before = h.service.queue.value;

      expect(await h.service.addToQueue(songs[2]), isTrue);

      expect(h.service.queue.value, same(before));
      verifyPlayerQueueUntouched();
    });

    test('morceau courant : false, même en fin de file', () async {
      final songs = await loaded(3, index: 2);

      expect(await h.service.addToQueue(songs[2]), isFalse);

      verifyPlayerQueueUntouched();
    });

    test(
      'un autre exemplaire du même chemin : déplacé, pas dupliqué',
      () async {
        final songs = await loaded(3, index: 2);
        final sameFile = buildSong(path: songs[0].path);

        expect(await h.service.addToQueue(sameFile), isTrue);

        expect(h.service.queue.value, moved(songs, 0, 2));
        verify(() => h.player.moveAudioSource(0, 2)).called(1);
      },
    );

    test('file vide : file à un morceau, sans lecture', () async {
      expect(await h.service.addToQueue(newSong), isTrue);

      expect(h.service.queue.value, [newSong]);
      verifyNever(() => h.player.play());
    });
  });

  group('moveInQueue', () {
    test('from == to : sans effet', () async {
      await loaded(4, index: 1);
      final before = h.service.queue.value;

      await h.service.moveInQueue(2, 2);

      expect(h.service.queue.value, same(before));
      verifyPlayerQueueUntouched();
    });

    test('bornes invalides : sans effet', () async {
      await loaded(4, index: 1);
      final before = h.service.queue.value;

      for (final (from, to) in [(-1, 1), (1, -1), (4, 0), (0, 4), (9, 9)]) {
        await h.service.moveInQueue(from, to);
      }

      expect(h.service.queue.value, same(before));
      expect(h.service.currentIndex, 1);
      verifyPlayerQueueUntouched();
    });

    test('file vide : sans effet', () async {
      await h.service.moveInQueue(0, 1);

      expect(h.service.queue.value, isEmpty);
      verifyPlayerQueueUntouched();
    });

    test('déplace la source de from à to', () async {
      final songs = await loaded(4, index: 0);

      await h.service.moveInQueue(1, 3);

      expect(h.service.queue.value, moved(songs, 1, 3));
      verify(() => h.player.moveAudioSource(1, 3)).called(1);
      verifyNever(() => h.player.insertAudioSource(any(), any()));
    });

    for (var current = 0; current < 4; current++) {
      test(
        'le morceau courant ($current) reste suivi après tout déplacement',
        () async {
          final songs = await loaded(4, index: current);

          for (var from = 0; from < 4; from++) {
            for (var to = 0; to < 4; to++) {
              if (from == to) continue;
              await h.service.loadQueue(songs, initialIndex: current);
              await h.service.moveInQueue(from, to);

              final reason = 'courant $current, $from -> $to';
              expect(
                h.service.queue.value,
                moved(songs, from, to),
                reason: reason,
              );
              expect(h.service.currentSong, songs[current], reason: reason);
              expect(h.service.playOrder.value, [0, 1, 2, 3], reason: reason);
            }
          }
        },
      );
    }

    test(
      'moveAudioSource qui lève : file locale déplacée et persistée',
      () async {
        final songs = await loaded(4, index: 2);
        when(
          () => h.player.moveAudioSource(any(), any()),
        ).thenAnswer((_) => Future<void>.error(platformException()));

        await h.service.moveInQueue(0, 3);

        expect(h.service.queue.value, moved(songs, 0, 3));
        expect(h.service.currentSong, songs[2]);
        await expectSessionMirrorsService(shuffled: false);
      },
    );
  });

  group('file en mode aléatoire', () {
    Future<List<Song>> shuffledQueue() =>
        loadedShuffled(10, index: shuffledCurrent, order: shuffledOrder);

    test("l'ordre initial vient du player", () async {
      await shuffledQueue();

      expect(h.service.playOrder.value, shuffledOrder);
      expect(h.service.currentIndex, shuffledCurrent);
    });

    group('playNext', () {
      test('absent : inséré à currentIndex + 1, juste après le courant dans '
          "l'ordre", () async {
        final songs = await shuffledQueue();

        expect(await h.service.playNext(newSong), isTrue);

        expect(h.service.queue.value, [
          ...songs.take(3),
          newSong,
          ...songs.skip(3),
        ]);
        expect(h.service.currentIndex, shuffledCurrent);
        expect(h.service.playOrder.value, [4, 0, 2, 3, 5, 1, 10, 9, 8, 7, 6]);
        expect(inPlayOrder()[3], newSong);
        verify(() => h.player.insertAudioSource(3, any())).called(1);
        verifyNever(() => h.player.moveAudioSource(any(), any()));
        verifyNever(() => h.player.shuffle());
        expectOrderPushed(h.service, sim);
      });

      test('absent, courant en fin d\'ordre : placé en fin', () async {
        await loadedShuffled(
          10,
          index: 5,
          order: const [3, 0, 2, 4, 1, 9, 8, 7, 6, 5],
        );
        await h.service.playNext(newSong);

        expect(h.service.currentSong, isNot(newSong));
        expect(inPlayOrder().last, newSong);
        expectOrderPushed(h.service, sim);
      });

      test("présent après le courant : seul l'ordre change", () async {
        final songs = await shuffledQueue();
        final before = h.service.queue.value;

        expect(await h.service.playNext(songs[1]), isTrue);

        expect(h.service.queue.value, same(before));
        expect(h.service.currentIndex, shuffledCurrent);
        expect(h.service.playOrder.value, [3, 0, 2, 1, 4, 9, 8, 7, 6, 5]);
        verify(
          () => h.player.moveAudioSource(shuffledCurrent, shuffledCurrent),
        ).called(1);
        verifyNever(() => h.player.shuffle());
        verifyNever(() => h.player.insertAudioSource(any(), any()));
        expectOrderPushed(h.service, sim);
      });

      test("présent avant le courant : seul l'ordre change", () async {
        final songs = await shuffledQueue();
        final before = h.service.queue.value;

        expect(await h.service.playNext(songs[3]), isTrue);

        expect(h.service.queue.value, same(before));
        expect(h.service.playOrder.value, [0, 2, 3, 4, 1, 9, 8, 7, 6, 5]);
        expect(inPlayOrder()[2], songs[3]);
        verify(
          () => h.player.moveAudioSource(shuffledCurrent, shuffledCurrent),
        ).called(1);
        verifyNever(() => h.player.shuffle());
        expectOrderPushed(h.service, sim);
      });

      test('déjà juste après le courant : true sans appel player', () async {
        final songs = await shuffledQueue();

        expect(await h.service.playNext(songs[4]), isTrue);

        verifyPlayerQueueUntouched();
        expect(h.service.playOrder.value, shuffledOrder);
      });

      test('morceau courant : false, aucun appel player', () async {
        final songs = await shuffledQueue();

        expect(await h.service.playNext(songs[shuffledCurrent]), isFalse);

        verifyPlayerQueueUntouched();
        expect(h.service.playOrder.value, shuffledOrder);
      });

      test('file vide : file à un morceau, ordre [0], sans mélange', () async {
        sim = ShuffleSimulator(h, enabled: true);

        expect(await h.service.playNext(newSong), isTrue);

        expect(h.service.queue.value, [newSong]);
        expect(h.service.playOrder.value, [0]);
        verifyNever(() => h.player.shuffle());
        await expectSessionMirrorsService(shuffled: true);
      });

      test(
        "l'ordre part avec l'insertion, sans appel supplémentaire",
        () async {
          await shuffledQueue();

          await h.service.playNext(newSong);

          verify(() => h.player.insertAudioSource(any(), any())).called(1);
          verifyNever(() => h.player.moveAudioSource(any(), any()));
          verifyNever(() => h.player.shuffle());
        },
      );
    });

    group('addToQueue', () {
      test("absent : ajouté en fin de file et d'ordre", () async {
        final songs = await shuffledQueue();

        expect(await h.service.addToQueue(newSong), isTrue);

        expect(h.service.queue.value, [...songs, newSong]);
        expect(h.service.playOrder.value, [...shuffledOrder, 10]);
        expect(inPlayOrder().last, newSong);
        verify(() => h.player.insertAudioSource(10, any())).called(1);
        verifyNever(() => h.player.shuffle());
        expectOrderPushed(h.service, sim);
      });

      test("présent : seul l'ordre change, déplacé en fin d'ordre", () async {
        final songs = await shuffledQueue();
        final before = h.service.queue.value;

        expect(await h.service.addToQueue(songs[0]), isTrue);

        expect(h.service.queue.value, same(before));
        expect(h.service.playOrder.value, [3, 2, 4, 1, 9, 8, 7, 6, 5, 0]);
        verify(
          () => h.player.moveAudioSource(shuffledCurrent, shuffledCurrent),
        ).called(1);
        verifyNever(() => h.player.shuffle());
        verifyNever(() => h.player.insertAudioSource(any(), any()));
        expectOrderPushed(h.service, sim);
      });

      test("déjà en fin d'ordre : true sans appel player", () async {
        final songs = await shuffledQueue();

        expect(await h.service.addToQueue(songs[5]), isTrue);

        verifyPlayerQueueUntouched();
      });

      test('morceau courant : false', () async {
        final songs = await shuffledQueue();

        expect(await h.service.addToQueue(songs[shuffledCurrent]), isFalse);

        verifyPlayerQueueUntouched();
      });
    });

    group('moveInQueue', () {
      test("réordonne l'ordre sans toucher la file ni la source", () async {
        await shuffledQueue();
        final before = h.service.queue.value;

        await h.service.moveInQueue(0, 3);

        expect(h.service.queue.value, same(before));
        expect(h.service.currentIndex, shuffledCurrent);
        expect(h.service.playOrder.value, [0, 2, 4, 3, 1, 9, 8, 7, 6, 5]);
        verify(
          () => h.player.moveAudioSource(shuffledCurrent, shuffledCurrent),
        ).called(1);
        verifyNever(() => h.player.shuffle());
        expectOrderPushed(h.service, sim);
      });

      test('déplacer le morceau courant : il reste le courant', () async {
        final songs = await shuffledQueue();

        await h.service.moveInQueue(2, 8);

        expect(h.service.currentIndex, shuffledCurrent);
        expect(h.service.currentSong, songs[shuffledCurrent]);
        expect(h.service.playOrder.value[8], shuffledCurrent);
        expectOrderPushed(h.service, sim);
      });

      test('bornes invalides et from == to : sans effet', () async {
        await shuffledQueue();

        for (final (from, to) in [(-1, 2), (2, -1), (10, 0), (0, 10), (3, 3)]) {
          await h.service.moveInQueue(from, to);
        }

        verifyPlayerQueueUntouched();
        expect(h.service.playOrder.value, shuffledOrder);
      });

      test('moveAudioSource(i, i) qui échoue : ordre local conservé, '
          'aucune demande pendante', () async {
        await shuffledQueue();
        when(
          () => h.player.moveAudioSource(any(), any()),
        ).thenAnswer((_) => Future<void>.error(platformException()));

        await h.service.moveInQueue(0, 3);

        expect(h.service.playOrder.value, [0, 2, 4, 3, 1, 9, 8, 7, 6, 5]);
        expect(sim.hasStaleRequest(h.service.playOrder.value), isFalse);
        await expectSessionMirrorsService(shuffled: true);
      });
    });

    group('removeAt', () {
      test(
        "l'ordre est à jour avant l'await du player (Dismissible)",
        () async {
          await shuffledQueue();
          final gate = Completer<void>();
          when(
            () => h.player.removeAudioSourceAt(any()),
          ).thenAnswer((_) => gate.future);

          final future = h.service.removeAt(1);

          expect(h.service.queue.value, hasLength(9));
          expect(h.service.playOrder.value, [2, 0, 1, 3, 8, 7, 6, 5, 4]);
          expect(h.service.currentIndex, 1);
          gate.complete();
          await future;
        },
      );

      test("l'ordre reste cohérent avec celui du player", () async {
        await shuffledQueue();

        await h.service.removeAt(1);

        expect(h.service.playOrder.value, [2, 0, 1, 3, 8, 7, 6, 5, 4]);
        expectOrderPushed(h.service, sim);
        verifyNever(() => h.player.shuffle());
      });
    });
  });

  group('persistance de la file', () {
    final operations =
        <String, Future<Object?> Function(PlayerService, List<Song>)>{
          'playNext absent': (service, _) => service.playNext(newSong),
          'playNext présent': (service, songs) => service.playNext(songs[1]),
          'addToQueue absent': (service, _) => service.addToQueue(newSong),
          'addToQueue présent': (service, songs) =>
              service.addToQueue(songs[0]),
          'moveInQueue': (service, _) => service.moveInQueue(0, 3),
          'removeAt': (service, _) => service.removeAt(1),
        };

    for (final entry in operations.entries) {
      test('${entry.key} : la session reflète la file réordonnée', () async {
        final songs = await loaded(10, index: 2);

        await entry.value(h.service, songs);

        await expectSessionMirrorsService(shuffled: false);
      });

      test('${entry.key} (aléatoire) : la session porte aussi '
          "l'ordre de lecture", () async {
        final songs = await loadedShuffled(
          10,
          index: shuffledCurrent,
          order: shuffledOrder,
        );

        await entry.value(h.service, songs);

        await expectSessionMirrorsService(shuffled: true);
        expectOrderPushed(h.service, sim);
      });
    }

    test('hors mode aléatoire : pas de shuffleOrder dans la session', () async {
      final songs = await loaded(4, index: 1);

      await h.service.playNext(songs[3]);

      expect(
        (await savedSession())?.toJson().containsKey('shuffleOrder'),
        isFalse,
      );
    });

    test('toggleShuffle : ordre persisté à l\'activation, retiré à la '
        'désactivation', () async {
      sim = ShuffleSimulator(h);
      await loaded(10, index: 3);

      await h.service.toggleShuffle();
      expect(h.service.playOrder.value, sim.indices);
      await expectSessionMirrorsService(shuffled: true);

      await h.service.toggleShuffle();
      expect(h.service.playOrder.value, List<int>.generate(10, (i) => i));
      await expectSessionMirrorsService(shuffled: false);
    });

    group('restauration', () {
      Future<({PlayerHarness harness, ShuffleSimulator simulator})> restore(
        SessionSnapshot snapshot, {
        required List<Song> songs,
        Future<List<Song>> Function(List<String> paths)? loadSongs,
      }) async {
        await PersistenceService.saveSession(snapshot);
        final harness = PlayerHarness(
          loadSongs: loadSongs ?? (_) async => songs,
        );
        addTearDown(harness.dispose);
        final simulator = ShuffleSimulator(harness);
        await harness.service.restoreSession();
        return (harness: harness, simulator: simulator);
      }

      SessionSnapshot snapshotOf(
        List<Song> songs, {
        List<int>? order,
        bool shuffle = true,
      }) => SessionSnapshot(
        paths: paths(songs),
        currentPath: songs[shuffledCurrent].path,
        currentIndex: shuffledCurrent,
        shuffle: shuffle,
        shuffleOrder: order,
      );

      test('ordre sauvé réappliqué si le mode aléatoire est actif et les '
          'chemins identiques', () async {
        final songs = buildSongs(10);

        final (:harness, :simulator) = await restore(
          snapshotOf(songs, order: shuffledOrder),
          songs: songs,
        );

        expect(harness.service.playOrder.value, shuffledOrder);
        verify(() => harness.player.setShuffleModeEnabled(true)).called(1);
        verify(
          () =>
              harness.player.moveAudioSource(shuffledCurrent, shuffledCurrent),
        ).called(1);
        verifyNever(() => harness.player.shuffle());
        expectOrderPushed(harness.service, simulator);
        expect((await savedSession())?.shuffleOrder, shuffledOrder);
        expect(harness.service.currentSong, songs[shuffledCurrent]);
      });

      final mismatches = <String, List<Song> Function(List<Song>)>{
        'un chemin a disparu': (songs) => songs.take(9).toList(),
        'les chemins sont réordonnés': (songs) => songs.reversed.toList(),
      };

      for (final entry in mismatches.entries) {
        test('ordre sauvé ignoré si ${entry.key}', () async {
          final songs = buildSongs(10);
          final restored = entry.value(songs);

          final (:harness, :simulator) = await restore(
            snapshotOf(songs, order: shuffledOrder),
            songs: restored,
          );

          final order = harness.service.playOrder.value;
          expect(
            order,
            unorderedEquals(List<int>.generate(restored.length, (i) => i)),
          );
          expect(order, simulator.indices);
          verifyNever(() => harness.player.shuffle());
          final session = await savedSession();
          expect(session?.paths, paths(restored));
          expect(session?.shuffleOrder, order);
        });
      }

      test(
        'mode aléatoire inactif : ordre sauvé ignoré, ordre naturel',
        () async {
          final songs = buildSongs(10);

          final (:harness, simulator: _) = await restore(
            snapshotOf(songs, order: shuffledOrder, shuffle: false),
            songs: songs,
          );

          expect(
            harness.service.playOrder.value,
            List<int>.generate(10, (i) => i),
          );
          verifyNever(() => harness.player.shuffle());
          expect((await savedSession())?.shuffleOrder, isNull);
        },
      );

      test(
        'mode aléatoire sans ordre sauvé : ordre du player, sans demande',
        () async {
          final songs = buildSongs(10);

          final (:harness, :simulator) = await restore(
            snapshotOf(songs),
            songs: songs,
          );

          expect(harness.service.playOrder.value, simulator.indices);
          verifyNever(() => harness.player.shuffle());
        },
      );

      test(
        'file réordonnée en mode aléatoire puis restaurée : ordre conservé',
        () async {
          await loadedShuffled(
            10,
            index: shuffledCurrent,
            order: shuffledOrder,
          );
          await h.service.playNext(newSong);
          await h.service.addToQueue(h.service.queue.value[0]);
          await h.service.moveInQueue(1, 6);
          final saved = h.service.queue.value;
          final byPath = {for (final song in saved) song.path: song};

          final (:harness, :simulator) = await restore(
            (await savedSession())!,
            songs: const [],
            loadSongs: (requested) async => [
              for (final path in requested) byPath[path]!,
            ],
          );

          expect(harness.service.queue.value, saved);
          expect(harness.service.playOrder.value, h.service.playOrder.value);
          expect(harness.service.currentSong, h.service.currentSong);
          expectOrderPushed(harness.service, simulator);
        },
      );

      test(
        'file réordonnée hors mode aléatoire puis restaurée : ordre conservé',
        () async {
          final songs = await loaded(5, index: 1);
          await h.service.playNext(songs[4]);
          await h.service.moveInQueue(0, 3);
          await h.service.addToQueue(songs[2]);
          final saved = h.service.queue.value;
          final byPath = {for (final song in saved) song.path: song};

          final (:harness, simulator: _) = await restore(
            (await savedSession())!,
            songs: const [],
            loadSongs: (requested) async => [
              for (final path in requested) byPath[path]!,
            ],
          );

          expect(paths(harness.service.queue.value), paths(saved));
          expect(harness.service.currentSong, songs[1]);
          expect(harness.service.currentIndex, h.service.currentIndex);
          expect(harness.service.playOrder.value, [0, 1, 2, 3, 4]);
        },
      );
    });
  });

  group('file d\'attente : concurrence', () {
    test('deux playNext sans await : exécutés dans l\'ordre', () async {
      final songs = await loaded(3, index: 0);
      final other = buildSong(path: '/musique/autre.mp3', title: 'Autre');
      final gate = Completer<void>();
      var inserts = 0;
      when(() => h.player.insertAudioSource(any(), any())).thenAnswer((_) {
        inserts++;
        return gate.future;
      });

      final first = h.service.playNext(newSong);
      final second = h.service.playNext(other);
      await pumpEventQueue();

      expect(inserts, 1);
      expect(h.service.queue.value, [songs[0], newSong, songs[1], songs[2]]);

      gate.complete();
      expect(await Future.wait([first, second]), [true, true]);

      expect(h.service.queue.value, [
        songs[0],
        other,
        newSong,
        songs[1],
        songs[2],
      ]);
      expect(inserts, 2);
    });

    test(
      'playNext puis moveInQueue sans await : appliqués dans l\'ordre',
      () async {
        final songs = await loaded(4, index: 0);

        final next = h.service.playNext(newSong);
        final move = h.service.moveInQueue(1, 4);
        await Future.wait([next, move]);

        expect(h.service.queue.value, [
          songs[0],
          songs[1],
          songs[2],
          songs[3],
          newSong,
        ]);
        verifyInOrder([
          () => h.player.insertAudioSource(1, any()),
          () => h.player.moveAudioSource(1, 4),
        ]);
      },
    );

    test(
      'deux playNext sans await en mode aléatoire : ordre cohérent',
      () async {
        final songs = await loadedShuffled(
          10,
          index: shuffledCurrent,
          order: shuffledOrder,
        );
        final other = buildSong(path: '/musique/autre.mp3', title: 'Autre');
        final gate = Completer<void>();
        sim.insertGate = gate;

        final first = h.service.playNext(newSong);
        final second = h.service.playNext(other);
        await pumpEventQueue();
        verify(() => h.player.insertAudioSource(any(), any())).called(1);
        gate.complete();
        await Future.wait([first, second]);

        expect(h.service.queue.value, hasLength(12));
        expect(inPlayOrder().sublist(2, 5), [
          songs[shuffledCurrent],
          other,
          newSong,
        ]);
        expectOrderPushed(h.service, sim);
        verifyNever(() => h.player.shuffle());
      },
    );

    group('pendant la préparation de la source (pochette)', () {
      late Completer<Uri?> artwork;
      late PlayerHarness slow;
      late List<IndexedAudioSource> sequence;

      Future<List<Song>> loadSlow() async {
        artwork = Completer<Uri?>();
        slow = PlayerHarness(
          resolveArtwork: (song) =>
              song == newSong ? artwork.future : Future<Uri?>.value(),
        );
        addTearDown(slow.dispose);
        final songs = buildSongs(4);
        await slow.service.loadQueue(songs, initialIndex: 0);
        sequence = fakeSequence(4);
        slow.service.stableIndexStream.listen((_) {});
        slow.emitSequence(sequence, 0);
        await pumpEventQueue();
        return songs;
      }

      test(
        'le morceau courant change : inséré après le nouveau courant',
        () async {
          final songs = await loadSlow();

          final pending = slow.service.playNext(newSong);
          await pumpEventQueue();
          slow.emitSequence(sequence, 1);
          await pumpEventQueue();
          artwork.complete(null);
          await pending;

          expect(slow.service.currentSong, songs[1]);
          expect(slow.service.queue.value, [
            songs[0],
            songs[1],
            newSong,
            songs[2],
            songs[3],
          ]);
          verify(() => slow.player.insertAudioSource(2, any())).called(1);
        },
      );

      test('un morceau retiré avant le courant : position relue', () async {
        final songs = await loadSlow();
        slow.emitSequence(sequence, 1);
        await pumpEventQueue();

        final pending = slow.service.playNext(newSong);
        await pumpEventQueue();
        await slow.service.removeAt(0);
        artwork.complete(null);
        await pending;

        expect(slow.service.queue.value, [
          songs[1],
          newSong,
          songs[2],
          songs[3],
        ]);
        expect(slow.service.currentSong, songs[1]);
        verify(() => slow.player.insertAudioSource(1, any())).called(1);
      });
    });

    test('un playNext rejoué avec le même morceau est idempotent', () async {
      await loaded(4, index: 1);
      await h.service.playNext(newSong);
      final queue = h.service.queue.value;
      final persisted = await savedPaths();

      expect(await h.service.playNext(newSong), isTrue);

      expect(h.service.queue.value, same(queue));
      expect(await savedPaths(), persisted);
      verify(() => h.player.insertAudioSource(any(), any())).called(1);
      verifyNever(() => h.player.moveAudioSource(any(), any()));
    });

    test('un addToQueue rejoué avec le même morceau est idempotent', () async {
      await loaded(4, index: 1);
      await h.service.addToQueue(newSong);
      final queue = h.service.queue.value;

      expect(await h.service.addToQueue(newSong), isTrue);

      expect(h.service.queue.value, same(queue));
      verify(() => h.player.insertAudioSource(any(), any())).called(1);
    });
  });

  group('file d\'attente : échec du player', () {
    final failures = <String, Object>{
      'PlatformException': platformException(),
      'PlayerException': playerException(),
    };

    for (final entry in failures.entries) {
      test('${entry.key} à insertAudioSource (playNext) : rollback de la file, '
          'false', () async {
        final songs = await loaded(4, index: 1);
        final before = h.service.queue.value;
        final orderBefore = h.service.playOrder.value;
        when(
          () => h.player.insertAudioSource(any(), any()),
        ).thenAnswer((_) => Future<void>.error(entry.value));

        expect(await h.service.playNext(newSong), isFalse);

        expect(h.service.queue.value, same(before));
        expect(h.service.playOrder.value, orderBefore);
        expect(h.service.currentIndex, 1);
        verify(() => h.player.removeAudioSourceAt(2)).called(1);
        expect(await savedPaths(), paths(songs));
      });

      test('${entry.key} à insertAudioSource (addToQueue, aléatoire) : '
          'rollback de la file ET de l\'ordre, false', () async {
        final songs = await loadedShuffled(
          10,
          index: shuffledCurrent,
          order: shuffledOrder,
        );
        final before = h.service.queue.value;
        sim.insertError = entry.value;

        expect(await h.service.addToQueue(newSong), isFalse);

        expect(h.service.queue.value, same(before));
        expect(h.service.playOrder.value, shuffledOrder);
        expect(h.service.currentIndex, shuffledCurrent);
        expect(sim.indices, shuffledOrder);
        expect(sim.hasStaleRequest(shuffledOrder), isFalse);
        verifyNever(() => h.player.shuffle());
        expect(await savedPaths(), paths(songs));
      });
    }

    test(
      'playNext en mode aléatoire : rollback puis nouvel essai réussi',
      () async {
        await loadedShuffled(10, index: shuffledCurrent, order: shuffledOrder);
        sim.insertError = platformException();
        expect(await h.service.playNext(newSong), isFalse);

        sim.insertError = null;
        expect(await h.service.playNext(newSong), isTrue);

        expect(h.service.queue.value, hasLength(11));
        expect(inPlayOrder()[3], newSong);
        expectOrderPushed(h.service, sim);
      },
    );
  });

  group('actions de lecture', () {
    test('seek : délègue au player', () async {
      await h.service.seek(const Duration(seconds: 42));
      verify(() => h.player.seek(const Duration(seconds: 42))).called(1);
    });

    test("toggleShuffle : file vide, active sans pousser d'ordre", () async {
      await h.service.toggleShuffle();

      verify(() => h.player.setShuffleModeEnabled(true)).called(1);
      verifyNever(() => h.player.moveAudioSource(any(), any()));
      verifyNever(() => h.player.shuffle());
    });

    test('toggleShuffle : active, tire un ordre morceau courant en tête et le '
        'pousse par moveAudioSource(i, i)', () async {
      sim = ShuffleSimulator(h);
      await loaded(10, index: 4);

      await h.service.toggleShuffle();

      verifyInOrder([
        () => h.player.setShuffleModeEnabled(true),
        () => h.player.moveAudioSource(4, 4),
      ]);
      verifyNever(() => h.player.shuffle());
      expect(isPermutationOf(h.service.playOrder.value, 10), isTrue);
      expect(h.service.playOrder.value.first, 4);
      expectOrderPushed(h.service, sim);
      expect((await savedSession())?.shuffleOrder, h.service.playOrder.value);
    });

    test('toggleShuffle : désactive, ordre naturel, sans mélanger', () async {
      sim = ShuffleSimulator(h, enabled: true);
      await loaded(5, index: 1);

      await h.service.toggleShuffle();

      verify(() => h.player.setShuffleModeEnabled(false)).called(1);
      verifyNever(() => h.player.shuffle());
      verifyNever(() => h.player.moveAudioSource(any(), any()));
      expect(h.service.playOrder.value, [0, 1, 2, 3, 4]);
      expect((await savedSession())?.shuffleOrder, isNull);
    });

    test('cycleLoopMode : off -> all -> one -> off', () async {
      const cycle = {
        LoopMode.off: LoopMode.all,
        LoopMode.all: LoopMode.one,
        LoopMode.one: LoopMode.off,
      };
      for (final entry in cycle.entries) {
        when(() => h.player.loopMode).thenReturn(entry.key);
        await h.service.cycleLoopMode();
        verify(() => h.player.setLoopMode(entry.value)).called(1);
      }
    });

    test('setSpeed : délègue au player', () async {
      await h.service.setSpeed(1.5);
      verify(() => h.player.setSpeed(1.5)).called(1);
    });
  });

  group('sauvegarde des modes de lecture', () {
    test('toggleShuffle : le mode est persisté', () async {
      await loaded(3, index: 1);
      when(() => h.player.shuffleModeEnabled).thenReturn(true);

      await h.service.toggleShuffle();

      final session = await savedSession();
      expect(session?.shuffle, isTrue);
      expect(session?.currentPath, h.service.currentSong?.path);
    });

    test('cycleLoopMode : le mode de répétition est persisté', () async {
      await loaded(2);
      when(() => h.player.loopMode).thenReturn(LoopMode.all);

      await h.service.cycleLoopMode();

      expect((await savedSession())?.loopMode, 'all');
    });

    test('setSpeed : la vitesse est persistée', () async {
      await loaded(2);
      when(() => h.player.speed).thenReturn(1.5);

      await h.service.setSpeed(1.5);

      expect((await savedSession())?.speed, 1.5);
    });

    test('la position du player est conservée dans la sauvegarde', () async {
      await loaded(2);
      when(() => h.player.position).thenReturn(const Duration(seconds: 12));

      await h.service.setSpeed(2);

      expect(await savedPosition(), const Duration(seconds: 12));
    });

    test("file vide : rien n'est sauvegardé", () async {
      await h.service.toggleShuffle();
      await h.service.cycleLoopMode();
      await h.service.setSpeed(1.5);

      expect(await savedSession(), isNull);
    });
  });

  group('restauration des modes de lecture', () {
    Future<PlayerHarness> restore(
      List<Song> songs,
      SessionSnapshot snapshot,
    ) async {
      await PersistenceService.saveSession(snapshot);
      final harness = PlayerHarness(loadSongs: (_) async => songs);
      addTearDown(harness.dispose);
      await harness.service.restoreSession();
      return harness;
    }

    test(
      'shuffle, répétition et vitesse appliqués après setAudioSources',
      () async {
        final songs = buildSongs(2);
        final harness = await restore(
          songs,
          SessionSnapshot(
            paths: paths(songs),
            shuffle: true,
            loopMode: 'one',
            speed: 1.25,
          ),
        );

        verifyInOrder([
          () => harness.player.setAudioSources(
            any(),
            initialIndex: any(named: 'initialIndex'),
            initialPosition: any(named: 'initialPosition'),
            shuffleOrder: any(named: 'shuffleOrder'),
          ),
          () => harness.player.setShuffleModeEnabled(true),
          () => harness.player.setLoopMode(LoopMode.one),
          () => harness.player.setSpeed(1.25),
        ]);
        verifyNever(() => harness.player.shuffle());
      },
    );

    test('loopMode inconnu : repli sur off', () async {
      final songs = buildSongs(2);
      final harness = await restore(
        songs,
        SessionSnapshot(paths: paths(songs), loopMode: 'inconnu'),
      );

      verify(() => harness.player.setLoopMode(LoopMode.off)).called(1);
    });

    test('la session sauvegardée reflète les modes restaurés', () async {
      final songs = buildSongs(2);
      final harness = PlayerHarness(loadSongs: (_) async => songs);
      addTearDown(harness.dispose);
      await PersistenceService.saveSession(
        SessionSnapshot(
          paths: paths(songs),
          shuffle: true,
          loopMode: 'all',
          speed: 1.5,
        ),
      );
      when(() => harness.player.setShuffleModeEnabled(any())).thenAnswer((
        i,
      ) async {
        when(
          () => harness.player.shuffleModeEnabled,
        ).thenReturn(i.positionalArguments.first as bool);
      });
      when(() => harness.player.setLoopMode(any())).thenAnswer((i) async {
        when(
          () => harness.player.loopMode,
        ).thenReturn(i.positionalArguments.first as LoopMode);
      });
      when(() => harness.player.setSpeed(any())).thenAnswer((i) async {
        when(
          () => harness.player.speed,
        ).thenReturn(i.positionalArguments.first as double);
      });

      await harness.service.restoreSession();

      final session = await savedSession();
      expect(session?.shuffle, isTrue);
      expect(session?.loopMode, 'all');
      expect(session?.speed, 1.5);
    });

    test("aucune sauvegarde avant l'application des modes", () async {
      final songs = buildSongs(2);
      final original = SessionSnapshot(
        paths: paths(songs),
        shuffle: true,
        loopMode: 'one',
        speed: 1.25,
      );
      await PersistenceService.saveSession(original);
      final harness = PlayerHarness(loadSongs: (_) async => songs);
      addTearDown(harness.dispose);
      SessionSnapshot? seenAtFirstMode;
      when(() => harness.player.setShuffleModeEnabled(any())).thenAnswer((
        _,
      ) async {
        seenAtFirstMode = await savedSession();
      });

      await harness.service.restoreSession();

      expect(seenAtFirstMode?.toJson(), original.toJson());
    });

    test(
      'chargement dépassé par un loadQueue utilisateur : ni modes, ni sauvegarde '
      'de la position restaurée',
      () async {
        final songs = buildSongs(2);
        await PersistenceService.saveSession(
          SessionSnapshot(
            paths: paths(songs),
            positionMs: 30000,
            shuffle: true,
            loopMode: 'one',
            speed: 1.25,
          ),
        );
        final slow = Completer<Uri?>();
        final harness = PlayerHarness(
          loadSongs: (_) async => songs,
          resolveArtwork: (s) =>
              s == songs.first ? slow.future : Future.value(),
        );
        addTearDown(harness.dispose);
        final userQueue = buildSongs(3);

        final restoring = harness.service.restoreSession();
        await pumpEventQueue();
        await harness.service.loadQueue(userQueue, initialIndex: 2);
        slow.complete(null);
        await restoring;

        verifyNever(() => harness.player.setShuffleModeEnabled(any()));
        verifyNever(() => harness.player.setLoopMode(any()));
        verifyNever(() => harness.player.setSpeed(any()));
        final session = await savedSession();
        expect(session?.paths, paths(userQueue));
        expect(session?.positionMs, 0);
        expect(harness.service.queue.value, userQueue);
      },
    );

    test(
      'PlayerInterruptedException au chargement : ni modes, ni sauvegarde',
      () async {
        final songs = buildSongs(2);
        final original = SessionSnapshot(
          paths: paths(songs),
          shuffle: true,
          speed: 1.25,
        );
        await PersistenceService.saveSession(original);
        final harness = PlayerHarness(loadSongs: (_) async => songs);
        addTearDown(harness.dispose);
        stubSetAudioSourcesThrows(
          harness,
          PlayerInterruptedException('remplacé'),
        );

        await harness.service.restoreSession();

        verifyNever(() => harness.player.setShuffleModeEnabled(any()));
        verifyNever(() => harness.player.setSpeed(any()));
        expect((await savedSession())?.toJson(), original.toJson());
      },
    );

    test('un mode qui échoue : les modes sauvegardés sont intacts', () async {
      final songs = buildSongs(2);
      final original = SessionSnapshot(
        paths: paths(songs),
        shuffle: true,
        loopMode: 'one',
        speed: 1.25,
      );
      await PersistenceService.saveSession(original);
      final harness = PlayerHarness(loadSongs: (_) async => songs);
      addTearDown(harness.dispose);
      when(
        () => harness.player.setSpeed(any()),
      ).thenAnswer((_) => Future<void>.error(StateError('vitesse refusée')));

      await harness.service.restoreSession();

      expect((await savedSession())?.toJson(), original.toJson());
      expect(harness.service.isRestoring.value, isFalse);
    });

    test('PlayerException : modes non appliqués', () async {
      final songs = buildSongs(2);
      await PersistenceService.saveSession(
        SessionSnapshot(paths: paths(songs), shuffle: true),
      );
      final harness = PlayerHarness(loadSongs: (_) async => songs);
      addTearDown(harness.dispose);
      stubSetAudioSourcesThrows(harness, playerException());

      await harness.service.restoreSession();

      verifyNever(() => harness.player.setShuffleModeEnabled(any()));
      verifyNever(() => harness.player.setSpeed(any()));
    });

    test('ancien format migré : restauré avec les modes par défaut', () async {
      final songs = buildSongs(2);
      SharedPreferences.setMockInitialValues({
        'playlist_paths': '["${songs[0].path}","${songs[1].path}"]',
        'current_index': 1,
        'current_path': songs[1].path,
        'current_position_ms': 5000,
      });
      final harness = PlayerHarness(loadSongs: (_) async => songs);
      addTearDown(harness.dispose);

      await harness.service.restoreSession();

      expect(harness.service.currentIndex, 1);
      verifySetAudioSources(
        harness,
        initialIndex: 1,
        initialPosition: const Duration(seconds: 5),
      ).called(1);
      verify(() => harness.player.setShuffleModeEnabled(false)).called(1);
      verify(() => harness.player.setLoopMode(LoopMode.off)).called(1);
      verify(() => harness.player.setSpeed(1.0)).called(1);
    });
  });

  group('togglePlayPause', () {
    test('en lecture : pause', () async {
      when(() => h.player.playing).thenReturn(true);
      await h.service.togglePlayPause();
      verify(() => h.player.pause()).called(1);
      verifyNever(() => h.player.play());
    });

    test('en pause : play', () async {
      await h.service.togglePlayPause();
      verify(() => h.player.play()).called(1);
      verifyNever(() => h.player.pause());
    });

    test('terminé : retour au début de la séquence puis play', () async {
      when(
        () => h.player.processingState,
      ).thenReturn(ProcessingState.completed);
      when(() => h.player.effectiveIndices).thenReturn(const [3, 1, 2]);

      await h.service.togglePlayPause();

      verifyInOrder([
        () => h.player.seek(Duration.zero, index: 3),
        () => h.player.play(),
      ]);
    });

    test('play qui échoue : erreur absorbée', () async {
      when(
        () => h.player.play(),
      ).thenAnswer((_) => Future<void>.error(playerException()));
      await h.service.togglePlayPause();
      await pumpEventQueue();
    });
  });

  group('seekToNext', () {
    test('sans suivant : aucun effet', () async {
      when(() => h.player.hasNext).thenReturn(false);
      await h.service.seekToNext();
      verifyNever(() => h.player.seekToNext());
      verifyNever(() => h.player.play());
    });

    test('avec suivant : seekToNext puis play', () async {
      await h.service.seekToNext();
      verifyInOrder([() => h.player.seekToNext(), () => h.player.play()]);
    });
  });

  group('seekToPrevious', () {
    test('position > 3 s : retour au début, sans play', () async {
      when(() => h.player.position).thenReturn(const Duration(seconds: 5));
      await h.service.seekToPrevious();
      verify(() => h.player.seek(Duration.zero)).called(1);
      verifyNever(() => h.player.seekToPrevious());
      verifyNever(() => h.player.play());
    });

    test('pas de précédent : retour au début, sans play', () async {
      when(() => h.player.hasPrevious).thenReturn(false);
      when(() => h.player.position).thenReturn(const Duration(seconds: 1));
      await h.service.seekToPrevious();
      verify(() => h.player.seek(Duration.zero)).called(1);
      verifyNever(() => h.player.seekToPrevious());
      verifyNever(() => h.player.play());
    });

    test('exactement 3 s avec précédent : piste précédente + play', () async {
      when(() => h.player.position).thenReturn(const Duration(seconds: 3));
      await h.service.seekToPrevious();
      verify(() => h.player.seekToPrevious()).called(1);
      verify(() => h.player.play()).called(1);
      verifyNever(() => h.player.seek(any()));
    });

    test('début de piste avec précédent : piste précédente + play', () async {
      await h.service.seekToPrevious();
      verify(() => h.player.seekToPrevious()).called(1);
      verify(() => h.player.play()).called(1);
    });
  });

  group('seekToIndex', () {
    test('index hors file : ignoré', () async {
      await loaded(3);
      await h.service.seekToIndex(-1);
      await h.service.seekToIndex(3);
      verifyNever(() => h.player.seek(any(), index: any(named: 'index')));
      verifyNever(() => h.player.play());
      verifyNever(() => h.player.pause());
    });

    test('file vide : ignoré', () async {
      await h.service.seekToIndex(0);
      verifyNever(() => h.player.seek(any(), index: any(named: 'index')));
    });

    test('autre index : seek au début de cet index puis play', () async {
      await loaded(3, index: 0);
      await h.service.seekToIndex(2);
      verifyInOrder([
        () => h.player.seek(Duration.zero, index: 2),
        () => h.player.play(),
      ]);
    });

    test('index courant terminé : relance cet index', () async {
      await loaded(3, index: 1);
      when(
        () => h.player.processingState,
      ).thenReturn(ProcessingState.completed);

      await h.service.seekToIndex(1);

      verifyInOrder([
        () => h.player.seek(Duration.zero, index: 1),
        () => h.player.play(),
      ]);
    });

    test('index courant en lecture : pause', () async {
      await loaded(3, index: 1);
      when(() => h.player.playing).thenReturn(true);
      await h.service.seekToIndex(1);
      verify(() => h.player.pause()).called(1);
      verifyNever(() => h.player.seek(any(), index: any(named: 'index')));
    });

    test('index courant en pause : play', () async {
      await loaded(3, index: 1);
      await h.service.seekToIndex(1);
      verify(() => h.player.play()).called(1);
      verifyNever(() => h.player.seek(any(), index: any(named: 'index')));
    });
  });

  group('stableIndexStream', () {
    Future<void> listenStable(void Function(int?) onIndex) async {
      h.service.stableIndexStream.listen(onIndex);
      await pumpEventQueue();
    }

    test('rejoue le dernier index à un abonné tardif', () async {
      await loaded(3);
      final first = <int?>[];
      await listenStable(first.add);

      h.emitSequence(fakeSequence(3), 1);
      await pumpEventQueue();

      final lateSubscriber = <int?>[];
      await listenStable(lateSubscriber.add);
      await pumpEventQueue();

      expect(first, [1]);
      expect(lateSubscriber, [1]);
    });

    test('flux partagé : un seul abonnement à sequenceStateStream', () async {
      await loaded(2);
      final a = <int?>[];
      final b = <int?>[];
      await listenStable(a.add);
      await listenStable(b.add);

      final seq = fakeSequence(2);
      h.emitSequence(seq, 0);
      h.emitSequence(seq, 1);
      await pumpEventQueue();

      expect(a, [0, 1]);
      expect(b, [0, 1]);
      verify(() => h.player.sequenceStateStream).called(1);
    });

    test('met à jour currentIndex', () async {
      final songs = await loaded(3);
      await listenStable((_) {});

      final seq = fakeSequence(3);
      h.emitSequence(seq, 0);
      h.emitSequence(seq, 2);
      await pumpEventQueue();

      expect(h.service.currentIndex, 2);
      expect(h.service.currentSong, songs[2]);
    });

    test('index hors file : propagé mais currentIndex inchangé', () async {
      await loaded(2, index: 1);
      final received = <int?>[];
      await listenStable(received.add);

      h.emitSequence(fakeSequence(5), 4);
      await pumpEventQueue();

      expect(received, [4]);
      expect(h.service.currentIndex, 1);
    });

    test('ignore les valeurs identiques consécutives', () async {
      await loaded(2);
      final received = <int?>[];
      await listenStable(received.add);

      final seq = fakeSequence(2);
      h.emitSequence(seq, 1);
      h.emitSequence(seq, 1);
      h.emitSequence(seq, 0);
      await pumpEventQueue();

      expect(received, [1, 0]);
    });

    test('ignore la séquence transitoire émise par un removeAt, garde la '
        'valeur corrigée', () async {
      final songs = await loaded(3, index: 1);
      final received = <int?>[];
      await listenStable(received.add);

      h.emitSequence(fakeSequence(3), 1);
      await h.service.removeAt(0);
      final after = fakeSequence(2);
      h.emitSequence(after, 1);
      h.emitSequence(after, 0);
      await pumpEventQueue();

      expect(received, [1, 0]);
      expect(h.service.currentIndex, 0);
      expect(h.service.currentSong, songs[1]);
    });

    test('séquence vide : émet null sans changer currentIndex', () async {
      await loaded(2, index: 1);
      final received = <int?>[];
      await listenStable(received.add);

      h.emitSequence(const [], null);
      await pumpEventQueue();

      expect(received, [null]);
      expect(h.service.currentIndex, 1);
    });
  });
}
