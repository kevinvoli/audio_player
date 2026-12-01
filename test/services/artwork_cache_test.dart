import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/artwork_cache.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/audio_fixtures.dart';

Future<R> _inline<R>(FutureOr<R> Function() computation) async => computation();

void main() {
  late Directory cache;
  late Map<String, EmbeddedArtwork?> artworks;
  late List<String> extractions;

  setUp(() async {
    cache = await Directory.systemTemp.createTemp('artwork_cache_test_');
    artworks = {};
    extractions = [];
  });

  tearDown(() => cache.delete(recursive: true));

  void setArtwork(
    String path, {
    List<int> bytes = const [1, 2, 3],
    String mimetype = 'image/jpeg',
  }) => artworks[path] = (bytes: Uint8List.fromList(bytes), mimetype: mimetype);

  EmbeddedArtwork? fakeExtract(String path) {
    extractions.add(path);
    return artworks[path];
  }

  Future<Uri?> resolve(String path) => artworkFileUri(
    Song(path: path),
    cacheDirectory: () async => cache,
    extract: fakeExtract,
    runInBackground: _inline,
  );

  group('stablePathHash', () {
    test('déterministe, 16 caractères hexadécimaux, sensible au chemin', () {
      expect(
        stablePathHash('/musique/a.mp3'),
        stablePathHash('/musique/a.mp3'),
      );
      expect(
        stablePathHash('/musique/a.mp3'),
        matches(RegExp(r'^[0-9a-f]{16}$')),
      );
      expect(
        stablePathHash('/musique/a.mp3'),
        isNot(stablePathHash('/musique/b.mp3')),
      );
    });

    test('valeur fixe (FNV-1a 64 bits) : stable entre deux lancements', () {
      expect(stablePathHash(''), 'cbf29ce484222325');
      expect(stablePathHash('a'), 'af63dc4c8601ec8c');
    });
  });

  group('artworkFileUri', () {
    test('morceau sans pochette : null, marqueur vide écrit', () async {
      expect(await resolve('/musique/a.mp3'), isNull);

      final files = Directory(
        '${cache.path}${Platform.pathSeparator}artwork',
      ).listSync().whereType<File>().toList();
      expect(files, hasLength(1));
      expect(files.single.path, endsWith('.none'));
      expect(files.single.lengthSync(), 0);
    });

    test('morceau sans pochette : pas relu au second appel', () async {
      await resolve('/musique/a.mp3');
      await resolve('/musique/a.mp3');

      expect(extractions, ['/musique/a.mp3']);
    });

    test('extraction en échec : null, pas de marqueur, relu ensuite', () async {
      var failing = true;
      Future<Uri?> run() => artworkFileUri(
        Song(path: '/musique/a.mp3'),
        cacheDirectory: () async => cache,
        extract: (path) {
          if (failing) throw const FileSystemException('illisible');
          return fakeExtract(path);
        },
        runInBackground: _inline,
      );

      expect(await run(), isNull);
      expect(cache.listSync(recursive: true).whereType<File>(), isEmpty);

      failing = false;
      setArtwork('/musique/a.mp3');
      expect(await run(), isNotNull);
    });

    test('écrit la pochette sous un nom dérivé du chemin', () async {
      setArtwork('/musique/a.mp3');

      final uri = await resolve('/musique/a.mp3');

      final file = File.fromUri(uri!);
      expect(file.existsSync(), isTrue);
      expect(file.readAsBytesSync(), [1, 2, 3]);
      expect(file.path, contains(stablePathHash('/musique/a.mp3')));
      expect(file.path, endsWith('.jpg'));
    });

    test('extension selon le type MIME', () async {
      setArtwork('/musique/a.mp3', mimetype: 'image/png');
      setArtwork('/musique/b.mp3', mimetype: 'image/webp');

      expect((await resolve('/musique/a.mp3'))!.path, endsWith('.png'));
      expect((await resolve('/musique/b.mp3'))!.path, endsWith('.webp'));
    });

    test('fichier existant réutilisé sans relire le morceau', () async {
      setArtwork('/musique/a.mp3');
      final first = await resolve('/musique/a.mp3');
      setArtwork('/musique/a.mp3', bytes: const [9, 9]);
      final second = await resolve('/musique/a.mp3');

      expect(second, first);
      expect(File.fromUri(second!).readAsBytesSync(), [1, 2, 3]);
      expect(extractions, ['/musique/a.mp3']);
    });

    test('deux morceaux : deux fichiers distincts', () async {
      setArtwork('/musique/a.mp3');
      setArtwork('/musique/b.mp3');

      final a = await resolve('/musique/a.mp3');
      final b = await resolve('/musique/b.mp3');

      expect(a, isNot(b));
    });

    test('deux résolutions concurrentes du même chemin : même URI', () async {
      setArtwork('/musique/a.mp3');

      final results = await Future.wait([
        for (var i = 0; i < 4; i++) resolve('/musique/a.mp3'),
      ]);

      expect(results, everyElement(isNotNull));
      expect(results.toSet(), hasLength(1));
      final file = File.fromUri(results.first!);
      expect(file.readAsBytesSync(), [1, 2, 3]);
      final artworkDir = file.parent.listSync().map((e) => e.path);
      expect(artworkDir.where((path) => path.endsWith('.part')), isEmpty);
    });

    test(
      'fichier et marqueur déjà sur disque : réutilisés sans extraction',
      () async {
        final dir = Directory('${cache.path}${Platform.pathSeparator}artwork')
          ..createSync();
        final withArt = stablePathHash('/musique/a.mp3');
        final withoutArt = stablePathHash('/musique/b.mp3');
        File(
          '${dir.path}${Platform.pathSeparator}$withArt.png',
        ).writeAsBytesSync([4, 5]);
        File(
          '${dir.path}${Platform.pathSeparator}$withoutArt.none',
        ).writeAsBytesSync([]);

        final uri = await resolve('/musique/a.mp3');

        expect(uri!.path, endsWith('$withArt.png'));
        expect(await resolve('/musique/b.mp3'), isNull);
        expect(extractions, isEmpty);
      },
    );

    test(
      'dossier cache demandé à chaque appel mais listé une seule fois',
      () async {
        setArtwork('/musique/a.mp3');
        await resolve('/musique/a.mp3');
        final file = File.fromUri((await resolve('/musique/a.mp3'))!);
        final sibling = File(
          '${file.parent.path}${Platform.pathSeparator}'
          '${stablePathHash('/musique/z.mp3')}.jpg',
        )..writeAsBytesSync([1]);

        // Créé hors de l'application après le listage : non vu, donc extrait.
        expect(sibling.existsSync(), isTrue);
        setArtwork('/musique/z.mp3', bytes: const [8]);
        await resolve('/musique/z.mp3');

        expect(extractions, ['/musique/a.mp3', '/musique/z.mp3']);
      },
    );

    test('échec du dossier cache : null, sans exception', () async {
      final uri = await artworkFileUri(
        Song(path: '/musique/a.mp3'),
        cacheDirectory: () async => throw const FileSystemException('plein'),
        extract: fakeExtract,
        runInBackground: _inline,
      );
      expect(uri, isNull);
    });

    test('isolate réel : pochette d\'un MP3 écrite sur disque', () async {
      final mp3 = await writeBytes(
        cache,
        'piste.mp3',
        buildMp3(title: 'T', picture: const [7, 8, 9, 10]),
      );

      final uri = await artworkFileUri(
        Song(path: mp3.path),
        cacheDirectory: () async => cache,
      );

      expect(uri!.path, endsWith('.png'));
      expect(File.fromUri(uri).readAsBytesSync(), [7, 8, 9, 10]);
    });

    test('isolate réel : MP3 sans pochette, null', () async {
      final mp3 = await writeBytes(cache, 'piste.mp3', buildMp3(title: 'T'));

      final uri = await artworkFileUri(
        Song(path: mp3.path),
        cacheDirectory: () async => cache,
      );

      expect(uri, isNull);
    });
  });

  group('readEmbeddedArtwork', () {
    test('première pochette du fichier, avec son type MIME', () async {
      final mp3 = await writeBytes(
        cache,
        'a.mp3',
        buildMp3(picture: const [1, 2, 3, 4], pictureMimetype: 'image/jpeg'),
      );

      final artwork = readEmbeddedArtwork(mp3.path)!;

      expect(artwork.bytes, [1, 2, 3, 4]);
      expect(artwork.mimetype, 'image/jpeg');
    });

    test('fichier sans pochette : null', () async {
      final mp3 = await writeBytes(cache, 'a.mp3', buildMp3(title: 'T'));
      expect(readEmbeddedArtwork(mp3.path), isNull);
    });

    test('fichier corrompu : exception', () async {
      final bad = await writeBytes(cache, 'bad.mp3', corruptBytes());
      expect(() => readEmbeddedArtwork(bad.path), throwsA(anything));
    });
  });

  group('readArtworkBytes', () {
    Future<Uint8List?> read(String path, {ArtworkExtractor? extract}) =>
        readArtworkBytes(
          path,
          cacheDirectory: () async => cache,
          extract: extract ?? fakeExtract,
          runInBackground: _inline,
        );

    test(
      'fichier déjà écrit pour la notification : relu sans extraction',
      () async {
        setArtwork('/musique/a.mp3', bytes: const [1, 2, 3]);
        await resolve('/musique/a.mp3');
        extractions.clear();

        expect(await read('/musique/a.mp3'), [1, 2, 3]);
        expect(extractions, isEmpty);
      },
    );

    test('marqueur .none : null sans extraction', () async {
      await resolve('/musique/a.mp3');
      extractions.clear();

      expect(await read('/musique/a.mp3'), isNull);
      expect(extractions, isEmpty);
    });

    test('inconnu du disque : extrait du fichier audio', () async {
      setArtwork('/musique/a.mp3', bytes: const [6]);

      expect(await read('/musique/a.mp3'), [6]);
      expect(extractions, ['/musique/a.mp3']);
    });

    test('erreur de lecture : propagée', () async {
      await expectLater(
        read('/musique/a.mp3', extract: (_) => throw StateError('boom')),
        throwsStateError,
      );
    });
  });

  group('ArtworkBytesCache', () {
    late int reads;
    late Map<String, Uint8List?> bytesByPath;
    Completer<void>? gate;

    ArtworkBytesCache build({int capacity = 50}) => ArtworkBytesCache(
      capacity: capacity,
      reader: (path) async {
        reads++;
        await gate?.future;
        return bytesByPath[path];
      },
    );

    setUp(() {
      reads = 0;
      gate = null;
      bytesByPath = {
        'a': Uint8List.fromList([1]),
        'b': Uint8List.fromList([2]),
        'c': Uint8List.fromList([3]),
      };
    });

    test('peek : null avant lecture, octets ensuite', () async {
      final bytesCache = build();
      expect(bytesCache.peek('a'), isNull);

      final bytes = await bytesCache.bytesFor('a');

      expect(bytes, [1]);
      expect(bytesCache.peek('a'), same(bytes));
    });

    test('second appel servi par le cache', () async {
      final bytesCache = build();
      await bytesCache.bytesFor('a');
      await bytesCache.bytesFor('a');

      expect(reads, 1);
    });

    test('absence de pochette (null) mémorisée aussi', () async {
      final bytesCache = build();
      expect(await bytesCache.bytesFor('inconnu'), isNull);
      expect(await bytesCache.bytesFor('inconnu'), isNull);

      expect(reads, 1);
      expect(bytesCache.peek('inconnu'), isNull);
    });

    test('requêtes concurrentes dédupliquées : une seule lecture', () async {
      final bytesCache = build();
      gate = Completer<void>();

      final futures = [
        bytesCache.bytesFor('a'),
        bytesCache.bytesFor('a'),
        bytesCache.bytesFor('a'),
      ];
      gate!.complete();
      final results = await Future.wait(futures);

      expect(reads, 1);
      expect(results.map((b) => b!.single), [1, 1, 1]);
    });

    test('capacité respectée : le moins récent est relu', () async {
      final bytesCache = build(capacity: 2);
      await bytesCache.bytesFor('a');
      await bytesCache.bytesFor('b');
      await bytesCache.bytesFor('c');
      expect(reads, 3);

      expect(bytesCache.peek('a'), isNull);
      await bytesCache.bytesFor('a');
      expect(reads, 4);
    });

    test('lecture en échec : null non mémorisé, nouvelle tentative', () async {
      var fail = true;
      final bytesCache = ArtworkBytesCache(
        reader: (path) async {
          reads++;
          if (fail) throw StateError('boom');
          return bytesByPath[path];
        },
      );

      expect(await bytesCache.bytesFor('a'), isNull);
      fail = false;
      expect(await bytesCache.bytesFor('a'), [1]);
      expect(reads, 2);
    });

    test('lecteur synchrone en échec : null, pas de future bloqué', () async {
      var fail = true;
      final bytesCache = ArtworkBytesCache(
        reader: (path) {
          if (fail) throw StateError('boom');
          return Future.value(bytesByPath[path]);
        },
      );

      expect(await bytesCache.bytesFor('a'), isNull);
      fail = false;
      expect(await bytesCache.bytesFor('a'), [1]);
    });

    test('lectures simultanées bornées, file vidée', () async {
      final gates = <String, Completer<Uint8List?>>{};
      var running = 0;
      var peak = 0;
      final bytesCache = ArtworkBytesCache(
        concurrency: 3,
        reader: (path) async {
          running++;
          if (running > peak) peak = running;
          final bytes = await (gates[path] = Completer<Uint8List?>()).future;
          running--;
          return bytes;
        },
      );

      final futures = [for (var i = 0; i < 8; i++) bytesCache.bytesFor('p$i')];
      await pumpEventQueue();
      expect(gates.keys, unorderedEquals(['p0', 'p1', 'p2']));

      while (gates.isNotEmpty) {
        final next = gates.keys.first;
        gates.remove(next)!.complete(Uint8List.fromList([1]));
        await pumpEventQueue();
      }
      await Future.wait(futures);

      expect(peak, 3);
      expect(running, 0);
    });

    test("demandes les plus récentes servies d'abord", () async {
      final order = <String>[];
      final release = Completer<void>();
      final bytesCache = ArtworkBytesCache(
        concurrency: 1,
        reader: (path) async {
          order.add(path);
          await release.future;
          return null;
        },
      );

      final futures = [
        bytesCache.bytesFor('p0'),
        bytesCache.bytesFor('p1'),
        bytesCache.bytesFor('p2'),
        bytesCache.bytesFor('p3'),
        bytesCache.bytesFor('p1'),
      ];
      release.complete();
      await Future.wait(futures);

      expect(order, ['p0', 'p1', 'p3', 'p2']);
    });

    test('lecteur par défaut (isolate) : pochette d\'un MP3', () async {
      final mp3 = await writeBytes(
        cache,
        'a.mp3',
        buildMp3(picture: const [5, 6, 7]),
      );
      final real = ArtworkBytesCache();

      expect(await real.bytesFor(mp3.path), [5, 6, 7]);
      expect(real.peek(mp3.path), [5, 6, 7]);
    });

    test('lecteur par défaut : fichier absent ou corrompu, null', () async {
      final bad = await writeBytes(cache, 'bad.mp3', corruptBytes());
      final real = ArtworkBytesCache();

      expect(await real.bytesFor('${cache.path}/absent.mp3'), isNull);
      expect(await real.bytesFor(bad.path), isNull);
    });
  });
}
