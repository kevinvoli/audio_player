import 'dart:io';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/artwork_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory cache;

  setUp(() async {
    cache = await Directory.systemTemp.createTemp('artwork_cache_test_');
  });

  tearDown(() => cache.delete(recursive: true));

  Song songWithPicture(
    String path, {
    List<int> bytes = const [1, 2, 3],
    String mimetype = 'image/jpeg',
  }) => Song(
    path: path,
    picture: Picture(
      Uint8List.fromList(bytes),
      mimetype,
      PictureType.coverFront,
    ),
  );

  Future<Uri?> resolve(Song song) =>
      artworkFileUri(song, cacheDirectory: () async => cache);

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
    test('morceau sans pochette : null, rien écrit', () async {
      expect(await resolve(Song(path: '/musique/a.mp3')), isNull);
      expect(cache.listSync(), isEmpty);
    });

    test('écrit la pochette sous un nom dérivé du chemin', () async {
      final uri = await resolve(songWithPicture('/musique/a.mp3'));

      final file = File.fromUri(uri!);
      expect(file.existsSync(), isTrue);
      expect(file.readAsBytesSync(), [1, 2, 3]);
      expect(file.path, contains(stablePathHash('/musique/a.mp3')));
      expect(file.path, endsWith('.jpg'));
    });

    test('extension selon le type MIME', () async {
      final uri = await resolve(
        songWithPicture('/musique/a.mp3', mimetype: 'image/png'),
      );
      expect(uri!.path, endsWith('.png'));
    });

    test('fichier existant réutilisé sans réécriture', () async {
      final first = await resolve(songWithPicture('/musique/a.mp3'));
      final second = await resolve(
        songWithPicture('/musique/a.mp3', bytes: const [9, 9]),
      );

      expect(second, first);
      expect(File.fromUri(second!).readAsBytesSync(), [1, 2, 3]);
    });

    test('deux morceaux : deux fichiers distincts', () async {
      final a = await resolve(songWithPicture('/musique/a.mp3'));
      final b = await resolve(songWithPicture('/musique/b.mp3'));

      expect(a, isNot(b));
    });

    test('deux résolutions concurrentes du même chemin : même URI', () async {
      final song = songWithPicture('/musique/a.mp3');

      final results = await Future.wait([
        for (var i = 0; i < 4; i++) resolve(song),
      ]);

      expect(results, everyElement(isNotNull));
      expect(results.toSet(), hasLength(1));
      final file = File.fromUri(results.first!);
      expect(file.readAsBytesSync(), [1, 2, 3]);
      final artworkDir = file.parent.listSync().map((e) => e.path);
      expect(artworkDir.where((path) => path.endsWith('.part')), isEmpty);
    });

    test('échec du dossier cache : null, sans exception', () async {
      final uri = await artworkFileUri(
        songWithPicture('/musique/a.mp3'),
        cacheDirectory: () async => throw const FileSystemException('plein'),
      );
      expect(uri, isNull);
    });
  });
}
