import 'package:audio_player/model/song.dart';
import 'package:audio_player/services/audio_source_factory.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../factories/song_factory.dart';

void main() {
  group('toAudioSource', () {
    test('URI fichier + MediaItem issu des métadonnées', () async {
      final song = Song(
        path: '/musique/a.mp3',
        title: 'Titre',
        artist: 'Artiste',
        album: 'Album',
      );

      final source =
          await toAudioSource(
                song,
                resolveArtwork: (_) async => Uri.file('/cache/a.jpg'),
              )
              as UriAudioSource;

      expect(source.uri, Uri.file('/musique/a.mp3'));
      final item = source.tag as MediaItem;
      expect(item.id, '/musique/a.mp3');
      expect(item.title, 'Titre');
      expect(item.artist, 'Artiste');
      expect(item.album, 'Album');
      expect(item.artUri, Uri.file('/cache/a.jpg'));
    });

    test('sans titre : nom du fichier sans extension', () async {
      final source =
          await toAudioSource(
                buildSong(path: '/musique/Mon morceau.flac'),
                resolveArtwork: noArtwork,
              )
              as UriAudioSource;

      final item = source.tag as MediaItem;
      expect(item.title, 'Mon morceau');
      expect(item.artist, isNull);
      expect(item.artUri, isNull);
    });

    Future<MediaItem> itemOf(
      Song song, {
      ArtworkResolver resolveArtwork = noArtwork,
    }) async {
      final source =
          await toAudioSource(song, resolveArtwork: resolveArtwork)
              as UriAudioSource;
      return source.tag as MediaItem;
    }

    test('nom de repli : seule la dernière extension est retirée', () async {
      final item = await itemOf(buildSong(path: '/musique/Vol.2 - live.m4a'));

      expect(item.title, 'Vol.2 - live');
    });

    test('titre vide ou blanc : repli sur le nom du fichier', () async {
      for (final title in ['', '   ']) {
        final item = await itemOf(
          buildSong(path: '/musique/x.mp3', title: title),
        );

        expect(item.title, 'x', reason: "titre : '$title'");
      }
    });

    test('le résolveur reçoit le morceau, une seule fois', () async {
      final song = buildSong(title: 'T');
      final received = <Song>[];

      await itemOf(
        song,
        resolveArtwork: (s) async {
          received.add(s);
          return null;
        },
      );

      expect(received, hasLength(1));
      expect(received.single, same(song));
    });

    test('chemin avec espaces et accents : URI fichier valide', () async {
      const path = '/musique/Été 2024/Côte d azur.mp3';
      final source =
          await toAudioSource(buildSong(path: path)) as UriAudioSource;

      expect(source.uri, Uri.file(path));
      expect(source.uri.toFilePath(), Uri.file(path).toFilePath());
      expect((source.tag as MediaItem).id, path);
    });

    test('résolveur en échec : l exception est propagée', () async {
      await expectLater(
        toAudioSource(
          buildSong(),
          resolveArtwork: (_) => Future<Uri?>.error(StateError('disque plein')),
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('idempotent : deux appels, mêmes champs', () async {
      final song = Song(
        path: '/musique/a.mp3',
        title: 'T',
        artist: 'A',
        album: 'B',
      );
      Future<Uri?> art(Song _) async => Uri.file('/cache/a.jpg');

      final first = await itemOf(song, resolveArtwork: art);
      final second = await itemOf(song, resolveArtwork: art);

      expect(
        (second.id, second.title, second.artist, second.album, second.artUri),
        (first.id, first.title, first.artist, first.album, first.artUri),
      );
    });
  });
}
