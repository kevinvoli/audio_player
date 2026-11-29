import 'dart:io';

import 'package:audio_player/services/song_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../helpers/audio_fixtures.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('song_loader_test_');
  });

  tearDown(() => dir.delete(recursive: true));

  Future<File> wav(String name, {String? title, String? artist}) =>
      writeBytes(dir, name, buildWav(title: title, artist: artist));

  group('supportedExtensions', () {
    test('formats attendus, en minuscules avec point', () {
      expect(SongLoader.supportedExtensions, {
        '.mp3',
        '.wav',
        '.m4a',
        '.flac',
        '.ogg',
        '.opus',
        '.aac',
      });
      for (final ext in SongLoader.supportedExtensions) {
        expect(ext, startsWith('.'));
        expect(ext, ext.toLowerCase());
      }
    });
  });

  group('fromPaths', () {
    test('liste vide : aucun morceau', () async {
      expect(await SongLoader.fromPaths(const []), isEmpty);
    });

    test('lit les métadonnées RIFF/INFO et la durée', () async {
      final file = await wav('a.wav', title: 'Titre WAV', artist: 'Artiste');

      final songs = await SongLoader.fromPaths([file.path]);

      expect(songs, hasLength(1));
      final song = songs.single;
      expect(song.path, file.path);
      expect(song.title, 'Titre WAV');
      expect(song.artist, 'Artiste');
      expect(song.durationMs, closeTo(1000, 5));
      expect(song.lyrics, isNull);
    });

    test('fichier absent ignoré, ordre des chemins conservé', () async {
      final first = await wav('b.wav', title: 'B');
      final second = await wav('a.wav', title: 'A');
      final missing = p.join(dir.path, 'absent.mp3');

      final songs = await SongLoader.fromPaths([
        first.path,
        missing,
        second.path,
      ]);

      expect(songs.map((s) => s.title), ['B', 'A']);
    });

    test('fichier corrompu ignoré sans exception', () async {
      final good = await wav('ok.wav', title: 'OK');
      final bad = await writeBytes(dir, 'bad.mp3', corruptBytes());
      final empty = await writeBytes(dir, 'vide.mp3', const []);

      final songs = await SongLoader.fromPaths([
        bad.path,
        good.path,
        empty.path,
      ]);

      expect(songs.map((s) => s.path), [good.path]);
    });

    test('chemin désignant un dossier : ignoré', () async {
      final sub = await Directory(p.join(dir.path, 'dossier.mp3')).create();
      expect(await SongLoader.fromPaths([sub.path]), isEmpty);
    });

    test('paroles chargées depuis le .lrc voisin', () async {
      final file = await wav('chanson.wav', title: 'Avec paroles');
      await writeText(
        dir,
        'chanson.lrc',
        '[00:01.00]Première ligne\n[00:02.50]Deuxième ligne\n',
      );

      final song = (await SongLoader.fromPaths([file.path])).single;

      expect(song.lyrics, isNotNull);
      expect(song.lyrics!.map((l) => l.text), [
        'Première ligne',
        'Deuxième ligne',
      ]);
      expect(song.lyrics!.first.timestamp, const Duration(seconds: 1));
      expect(
        song.lyrics!.last.timestamp,
        const Duration(seconds: 2, milliseconds: 500),
      );
    });

    test(
      '.lrc sans ligne horodatée : paroles null, morceau conservé',
      () async {
        final file = await wav('s.wav', title: 'Sans paroles');
        await writeText(dir, 's.lrc', 'juste du texte\nsans horodatage\n');

        final song = (await SongLoader.fromPaths([file.path])).single;

        expect(song.title, 'Sans paroles');
        expect(song.lyrics, isNull);
      },
    );

    test(
      '.lrc illisible (UTF-8 invalide) : paroles null, morceau conservé',
      () async {
        final file = await wav('u.wav', title: 'Lrc casse');
        await writeBytes(dir, 'u.lrc', const [0xFF, 0xFE, 0xFD, 0x80]);

        final song = (await SongLoader.fromPaths([file.path])).single;

        expect(song.title, 'Lrc casse');
        expect(song.lyrics, isNull);
      },
    );

    test('idempotent : deux chargements donnent le même résultat', () async {
      final file = await wav('i.wav', title: 'Idem', artist: 'Moi');
      final bad = await writeBytes(dir, 'bad.mp3', corruptBytes());
      final paths = [file.path, bad.path];

      final first = await SongLoader.fromPaths(paths);
      final second = await SongLoader.fromPaths(paths);

      expect(second.map((s) => (s.path, s.title, s.artist, s.durationMs)), [
        for (final s in first) (s.path, s.title, s.artist, s.durationMs),
      ]);
    });
  });

  group('fromDirectory', () {
    test('dossier inexistant : résultat vide sans exception', () async {
      final result = await SongLoader.fromDirectory(
        p.join(dir.path, 'inexistant'),
      );
      expect(result.songs, isEmpty);
      expect(result.skipped, 0);
    });

    test('dossier vide : résultat vide', () async {
      final result = await SongLoader.fromDirectory(dir.path);
      expect(result.songs, isEmpty);
      expect(result.skipped, 0);
    });

    test('extensions non supportées ignorées et non comptées', () async {
      await writeText(dir, 'notes.txt', 'bonjour');
      await writeText(dir, 'chanson.lrc', '[00:01.00]x');
      await writeBytes(dir, 'image.jpg', corruptBytes());
      await writeBytes(dir, 'sans_extension', corruptBytes());

      final result = await SongLoader.fromDirectory(dir.path);

      expect(result.songs, isEmpty);
      expect(result.skipped, 0);
    });

    test('fichier corrompu compté en skipped, sans exception', () async {
      await writeBytes(dir, 'bad.mp3', corruptBytes());
      await writeBytes(dir, 'vide.flac', const []);

      final result = await SongLoader.fromDirectory(dir.path);

      expect(result.songs, isEmpty);
      expect(result.skipped, 2);
    });

    test(
      'mélange : valides chargés, corrompus comptés, autres ignorés',
      () async {
        await wav('un.wav', title: 'Un');
        await wav('deux.wav', title: 'Deux');
        await writeBytes(dir, 'bad.mp3', corruptBytes());
        await writeText(dir, 'readme.txt', 'ignoré');

        final result = await SongLoader.fromDirectory(dir.path);

        expect(result.songs.map((s) => s.title).toSet(), {'Un', 'Deux'});
        expect(result.songs, hasLength(2));
        expect(result.skipped, 1);
      },
    );

    test('extension en majuscules acceptée', () async {
      await wav('GRAND.WAV', title: 'Majuscules');

      final result = await SongLoader.fromDirectory(dir.path);

      expect(result.songs.single.title, 'Majuscules');
    });

    test('non récursif : sous-dossiers et dossiers .mp3 ignorés', () async {
      final sub = await Directory(p.join(dir.path, 'sub')).create();
      await writeBytes(sub, 'cache.wav', buildWav(title: 'Caché'));
      await Directory(p.join(dir.path, 'faux.mp3')).create();
      await wav('racine.wav', title: 'Racine');

      final result = await SongLoader.fromDirectory(dir.path);

      expect(result.songs.map((s) => s.title), ['Racine']);
      expect(result.skipped, 0);
    });

    test('paroles du .lrc voisin chargées', () async {
      await wav('x.wav', title: 'X');
      await writeText(dir, 'x.lrc', '[01:00.00]Une minute\n');

      final result = await SongLoader.fromDirectory(dir.path);

      final lyrics = result.songs.single.lyrics;
      expect(lyrics, isNotNull);
      expect(lyrics!.single.timestamp, const Duration(minutes: 1));
    });

    test('idempotent : deux scans donnent le même résultat', () async {
      await wav('a.wav', title: 'A');
      await writeBytes(dir, 'bad.mp3', corruptBytes());

      final first = await SongLoader.fromDirectory(dir.path);
      final second = await SongLoader.fromDirectory(dir.path);

      expect(second.songs.map((s) => s.path).toSet(), {
        for (final s in first.songs) s.path,
      });
      expect(second.skipped, first.skipped);
    });
  });
}
