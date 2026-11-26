import 'package:audio_player/utils/lrc_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LrcParser.parse', () {
    test('parse le format [mm:ss.xx] texte', () {
      final lines = LrcParser.parse('[01:23.45] Bonjour');

      expect(lines, hasLength(1));
      expect(
        lines.first.timestamp,
        const Duration(minutes: 1, seconds: 23, milliseconds: 450),
      );
      expect(lines.first.text, 'Bonjour');
    });

    test('trie les lignes par horodatage', () {
      final lines = LrcParser.parse('[00:10.00] Deux\n[00:05.00] Un');

      expect(lines.map((l) => l.text), ['Un', 'Deux']);
    });

    test('ignore les lignes sans horodatage ou au texte vide', () {
      final lines = LrcParser.parse(
        '[ti:Titre]\ntexte seul\n[00:01.00]\n[00:02.00] Ok',
      );

      expect(lines.map((l) => l.text), ['Ok']);
    });

    test('plusieurs horodatages sur une ligne : une entrée par horodatage', () {
      final lines = LrcParser.parse('[00:10.00][00:20.50] Refrain');

      expect(lines.map((l) => l.timestamp), [
        const Duration(seconds: 10),
        const Duration(seconds: 20, milliseconds: 500),
      ]);
      expect(lines.map((l) => l.text), ['Refrain', 'Refrain']);
    });

    test('horodatages multiples non ordonnés : triés globalement', () {
      final lines = LrcParser.parse('[00:30.00][00:05.00] A\n[00:10.00] B');

      expect(lines.map((l) => l.text), ['A', 'B', 'A']);
    });

    test('format [mm:ss] sans fraction', () {
      final lines = LrcParser.parse('[02:05] Sans centièmes');

      expect(lines.single.timestamp, const Duration(minutes: 2, seconds: 5));
      expect(lines.single.text, 'Sans centièmes');
    });

    test('format [mm:ss:xx] avec deux-points', () {
      final lines = LrcParser.parse('[01:02:50] Deux-points');

      expect(
        lines.single.timestamp,
        const Duration(minutes: 1, seconds: 2, milliseconds: 500),
      );
    });

    test('minutes sur plus de deux chiffres', () {
      final lines = LrcParser.parse('[120:30.00] Long');

      expect(lines.single.timestamp, const Duration(minutes: 120, seconds: 30));
    });

    test('fraction à 3 chiffres = millisecondes, à 1 chiffre = dixièmes', () {
      final lines = LrcParser.parse('[00:01.123] A\n[00:02.5] B');

      expect(lines[0].timestamp, const Duration(seconds: 1, milliseconds: 123));
      expect(lines[1].timestamp, const Duration(seconds: 2, milliseconds: 500));
    });

    test('fins de ligne CRLF', () {
      final lines = LrcParser.parse('[00:01.00] Un\r\n[00:02.00] Deux\r\n');

      expect(lines.map((l) => l.text), ['Un', 'Deux']);
    });

    test('contenu vide : liste vide', () {
      expect(LrcParser.parse(''), isEmpty);
    });

    test('tags de métadonnées ignorés ([ar:], [offset:])', () {
      final lines = LrcParser.parse(
        '[ar:Artiste]\n[offset:500]\n[00:01.00] Ok',
      );

      expect(lines.map((l) => l.text), ['Ok']);
    });

    test('un crochet dans le texte n\'est pas pris pour un horodatage', () {
      final lines = LrcParser.parse('[00:01.00] Texte [00:02.00] suite');

      expect(lines, hasLength(1));
      expect(lines.single.text, 'Texte [00:02.00] suite');
    });
  });
}
