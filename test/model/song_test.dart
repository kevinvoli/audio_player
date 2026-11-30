import 'package:audio_player/model/song.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Song.displayArtist', () {
    test('artiste renseigné : conservé', () {
      expect(Song(path: '/a.mp3', artist: 'Queen').displayArtist, 'Queen');
    });

    test('artiste null : Artiste inconnu', () {
      expect(Song(path: '/a.mp3').displayArtist, 'Artiste inconnu');
    });

    test('artiste vide : Artiste inconnu', () {
      expect(Song(path: '/a.mp3', artist: '').displayArtist, 'Artiste inconnu');
    });

    test('artiste blanc : Artiste inconnu', () {
      expect(
        Song(path: '/a.mp3', artist: '   ').displayArtist,
        'Artiste inconnu',
      );
    });
  });

  group('Song.displayTitle', () {
    test('titre renseigné : conservé tel quel', () {
      expect(
        Song(path: '/musique/a.mp3', title: 'Mon titre').displayTitle,
        'Mon titre',
      );
    });

    test('titre null : nom du fichier sans extension', () {
      expect(
        Song(path: '/musique/Mon morceau.flac').displayTitle,
        'Mon morceau',
      );
    });

    test('titre vide : nom du fichier sans extension', () {
      expect(Song(path: '/musique/x.mp3', title: '').displayTitle, 'x');
    });

    test('titre blanc : nom du fichier sans extension', () {
      expect(Song(path: '/musique/x.mp3', title: '   ').displayTitle, 'x');
    });

    test('extension multiple : seule la dernière est retirée', () {
      expect(
        Song(path: '/musique/Vol.2 - live.m4a').displayTitle,
        'Vol.2 - live',
      );
    });

    test('titre avec espaces autour : non modifié', () {
      expect(Song(path: '/musique/a.mp3', title: ' A ').displayTitle, ' A ');
    });
  });
}
