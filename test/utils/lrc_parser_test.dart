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
  });
}
