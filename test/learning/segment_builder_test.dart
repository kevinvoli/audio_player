import 'package:audio_player/learning/models/segment.dart';
import 'package:audio_player/learning/services/segment_builder.dart';
import 'package:audio_player/utils/lrc_parser.dart';
import 'package:flutter_test/flutter_test.dart';

LrcLine _line(int ms, String text) => LrcLine(
  timestamp: Duration(milliseconds: ms),
  text: text,
);

Duration _ms(int ms) => Duration(milliseconds: ms);

void _expectContiguous(List<Segment> segments) {
  for (var i = 0; i < segments.length; i++) {
    expect(segments[i].index, i);
    expect(segments[i].end > segments[i].start, isTrue);
    if (i > 0) expect(segments[i].start, segments[i - 1].end);
  }
}

void main() {
  group('SegmentBuilder.fromLrc', () {
    test('paroles vides', () {
      final result = SegmentBuilder.fromLrc(const []);

      expect(result.segments, isEmpty);
      expect(result.overlongIndexes, isEmpty);
    });

    test('ignore les lignes au texte vide ou blanc', () {
      final result = SegmentBuilder.fromLrc([
        _line(0, '   '),
        _line(1000, ''),
        _line(2000, ' Ok '),
      ]);

      expect(result.segments.map((s) => s.text), ['Ok']);
    });

    test('une seule ligne sans total : fin à début + 5 s', () {
      final result = SegmentBuilder.fromLrc([_line(2000, 'Seule')]);

      expect(result.segments, hasLength(1));
      final segment = result.segments.single;
      expect(segment.index, 0);
      expect(segment.start, _ms(2000));
      expect(segment.end, _ms(7000));
      expect(segment.text, 'Seule');
      expect(segment.translation, isNull);
      expect(segment.source, SegmentSource.lrc);
    });

    test('une seule ligne avec total : fin au total', () {
      final result = SegmentBuilder.fromLrc([
        _line(2000, 'Seule'),
      ], total: _ms(9000));

      expect(result.segments.single.end, _ms(9000));
    });

    test('total nul ou négatif : ignoré', () {
      final zero = SegmentBuilder.fromLrc([
        _line(2000, 'Seule'),
      ], total: Duration.zero);
      final negative = SegmentBuilder.fromLrc([
        _line(2000, 'Seule'),
      ], total: const Duration(seconds: -3));

      expect(zero.segments.single.end, _ms(7000));
      expect(negative.segments.single.end, _ms(7000));
    });

    test('total inférieur ou égal au début : toutes les lignes ignorées', () {
      final result = SegmentBuilder.fromLrc([
        _line(5000, 'A'),
        _line(8000, 'B'),
      ], total: _ms(5000));

      expect(result.segments, isEmpty);
    });

    test('lignes au-delà du total ignorées, dernier segment fini au total', () {
      final result = SegmentBuilder.fromLrc([
        _line(1000, 'A'),
        _line(4000, 'B'),
        _line(10000, 'C'),
        _line(12000, 'D'),
      ], total: _ms(10000));

      expect(result.segments.map((s) => s.text), ['A', 'B']);
      expect(result.segments.last.end, _ms(10000));
    });

    test("la fin d'un segment est le début du suivant", () {
      final result = SegmentBuilder.fromLrc([
        _line(1000, 'A'),
        _line(4000, 'B'),
        _line(9000, 'C'),
      ]);

      expect(result.segments.map((s) => s.start), [
        _ms(1000),
        _ms(4000),
        _ms(9000),
      ]);
      expect(result.segments.map((s) => s.end), [
        _ms(4000),
        _ms(9000),
        _ms(14000),
      ]);
      _expectContiguous(result.segments);
    });

    test('horodatages identiques : fusionnés, textes joints', () {
      final result = SegmentBuilder.fromLrc([
        _line(1000, 'Hello'),
        _line(1000, 'Bonjour'),
        _line(5000, 'Suite'),
      ]);

      expect(result.segments.map((s) => s.text), ['Hello Bonjour', 'Suite']);
      expect(result.segments.first.end, _ms(5000));
    });

    test('texte identique au même horodatage : gardé une seule fois', () {
      final result = SegmentBuilder.fromLrc([
        _line(1000, 'Refrain'),
        _line(1000, 'Refrain'),
        _line(1000, ' Refrain '),
      ]);

      expect(result.segments.single.text, 'Refrain');
    });

    test('entrée non triée : triée, tri stable à horodatage égal', () {
      final result = SegmentBuilder.fromLrc([
        _line(9000, 'C'),
        _line(1000, 'A1'),
        _line(4000, 'B'),
        _line(1000, 'A2'),
      ]);

      expect(result.segments.map((s) => s.text), ['A1 A2', 'B', 'C']);
      _expectContiguous(result.segments);
    });

    test("ne modifie pas la liste d'entrée", () {
      final input = [_line(9000, 'C'), _line(1000, 'A')];

      SegmentBuilder.fromLrc(input);

      expect(input.map((l) => l.text), ['C', 'A']);
    });

    test('segment court fusionné avec le suivant', () {
      final result = SegmentBuilder.fromLrc([
        _line(1000, 'A'),
        _line(1500, 'B'),
        _line(6000, 'C'),
      ]);

      expect(result.segments.map((s) => s.text), ['A B', 'C']);
      expect(result.segments.first.start, _ms(1000));
      expect(result.segments.first.end, _ms(6000));
    });

    test('fusion répétée tant que le résultat est trop court', () {
      final result = SegmentBuilder.fromLrc([
        _line(1000, 'A'),
        _line(1300, 'B'),
        _line(1600, 'C'),
        _line(5000, 'D'),
      ]);

      expect(result.segments.map((s) => s.text), ['A B C', 'D']);
      expect(result.segments.first.end, _ms(5000));
    });

    test('exactement 800 ms : conservé', () {
      final result = SegmentBuilder.fromLrc([
        _line(1000, 'A'),
        _line(1800, 'B'),
        _line(5000, 'C'),
      ]);

      expect(result.segments.map((s) => s.text), ['A', 'B', 'C']);
    });

    test('dernier segment trop court fusionné avec le précédent', () {
      final result = SegmentBuilder.fromLrc([
        _line(1000, 'A'),
        _line(5000, 'B'),
      ], total: _ms(5500));

      expect(result.segments, hasLength(1));
      expect(result.segments.single.text, 'A B');
      expect(result.segments.single.start, _ms(1000));
      expect(result.segments.single.end, _ms(5500));
    });

    test('segment unique trop court : conservé', () {
      final result = SegmentBuilder.fromLrc([
        _line(1000, 'A'),
      ], total: _ms(1400));

      expect(result.segments, hasLength(1));
      expect(result.segments.single.end, _ms(1400));
    });

    test('tous les segments trop courts : un seul segment couvrant tout', () {
      final result = SegmentBuilder.fromLrc([
        _line(0, 'A'),
        _line(200, 'B'),
        _line(400, 'C'),
      ], total: _ms(600));

      expect(result.segments, hasLength(1));
      expect(result.segments.single.text, 'A B C');
      expect(result.segments.single.end, _ms(600));
    });

    test('longue phrase à ponctuation forte : coupée, couverture exacte', () {
      const text =
          'Première phrase assez longue. Deuxième phrase encore plus longue ! '
          'Troisième ? Quatrième; cinquième: sixième… Fin';
      final result = SegmentBuilder.fromLrc([
        _line(2000, text),
        _line(40000, 'Suite'),
      ]);

      final parts = result.segments.sublist(0, result.segments.length - 1);
      expect(result.segments.last.text, 'Suite');
      expect(parts.first.start, _ms(2000));
      expect(parts.last.end, _ms(40000));
      expect(parts.map((s) => s.text).join(' '), text);
      expect(parts.first.text, 'Première phrase assez longue.');
      expect(result.overlongIndexes, isEmpty);
      _expectContiguous(result.segments);
    });

    test('durée des morceaux proportionnelle aux caractères', () {
      final result = SegmentBuilder.fromLrc([
        _line(0, '${'a' * 9}. ${'b' * 30}'),
        _line(40000, 'Suite'),
      ]);

      expect(result.segments, hasLength(3));
      expect(result.segments[0].end, _ms(10000));
      expect(result.segments[1].end, _ms(40000));
    });

    test('ponctuation CJK forte sans espace : coupe sans partie vide', () {
      const text = '你好吗？我很好。。谢谢你！再见';
      final result = SegmentBuilder.fromLrc([
        _line(0, text),
        _line(30000, 'Suite'),
      ]);

      final parts = result.segments.sublist(0, result.segments.length - 1);
      expect(parts.map((s) => s.text), ['你好吗？', '我很好。。', '谢谢你！', '再见']);
      expect(parts.every((s) => s.text.isNotEmpty), isTrue);
      expect(parts.last.end, _ms(30000));
      expect(result.overlongIndexes, isEmpty);
      _expectContiguous(result.segments);
    });

    test('ponctuation CJK finale : pas de segment vide', () {
      final result = SegmentBuilder.fromLrc([
        _line(0, '你好吗？我很好。'),
        _line(30000, 'Suite'),
      ]);

      expect(result.segments.map((s) => s.text), ['你好吗？', '我很好。', 'Suite']);
    });

    test('ponctuation forte prioritaire sur les virgules', () {
      final result = SegmentBuilder.fromLrc([
        _line(0, 'Un, deux, trois. Quatre, cinq'),
        _line(30000, 'Suite'),
      ]);

      expect(result.segments.map((s) => s.text), [
        'Un, deux, trois.',
        'Quatre, cinq',
        'Suite',
      ]);
    });

    test('à défaut de ponctuation forte : coupe sur les virgules', () {
      final result = SegmentBuilder.fromLrc([
        _line(0, 'Un mot, deux mots, trois mots'),
        _line(30000, 'Suite'),
      ]);

      expect(result.segments.map((s) => s.text), [
        'Un mot,',
        'deux mots,',
        'trois mots',
        'Suite',
      ]);
      expect(result.overlongIndexes, isEmpty);
      _expectContiguous(result.segments);
    });

    test('ponctuation sans espace derrière : pas de coupe', () {
      final result = SegmentBuilder.fromLrc([
        _line(0, '3.14,15;92:65'),
        _line(30000, 'Suite'),
      ]);

      expect(result.segments.first.text, '3.14,15;92:65');
      expect(result.overlongIndexes, [0]);
    });

    test('sans ponctuation : laissé tel quel et signalé', () {
      final result = SegmentBuilder.fromLrc([
        _line(0, 'une très longue phrase sans aucune ponctuation'),
        _line(20000, 'Courte'),
      ]);

      expect(result.segments, hasLength(2));
      expect(result.segments.first.end, _ms(20000));
      expect(result.overlongIndexes, [0]);
    });

    test('dernier segment sans total : fin à 5 s, non signalé', () {
      final result = SegmentBuilder.fromLrc([_line(0, 'Fin')]);

      expect(result.segments.single.end, _ms(5000));
      expect(result.overlongIndexes, isEmpty);
    });

    test('morceaux de 0 ms après coupe : contigus, sans segment vide', () {
      final text = '${'a' * 40000}. b. c.';
      final result = SegmentBuilder.fromLrc([
        _line(1000, text),
        _line(17000, 'Suite'),
      ]);

      _expectContiguous(result.segments);
      expect(result.segments.first.start, _ms(1000));
      expect(result.segments.last.text, 'Suite');
      final parts = result.segments.sublist(0, result.segments.length - 1);
      expect(parts.last.end, _ms(17000));
      expect(parts.map((s) => s.text).join(' '), text);
    });

    test("dernier segment long à ponctuation : coupé jusqu'au total", () {
      final result = SegmentBuilder.fromLrc([
        _line(0, 'Début.'),
        _line(1000, 'Une phrase. Une autre phrase.'),
      ], total: _ms(41000));

      expect(result.segments.map((s) => s.text), [
        'Début.',
        'Une phrase.',
        'Une autre phrase.',
      ]);
      expect(result.segments.last.end, _ms(41000));
      _expectContiguous(result.segments);
    });

    test('morceaux trop courts après coupe : refusionnés', () {
      final result = SegmentBuilder.fromLrc([
        _line(0, '${'a' * 2000}. b. c.'),
        _line(20000, 'Suite'),
      ]);

      expect(result.segments.map((s) => s.text), [
        '${'a' * 2000}. b. c.',
        'Suite',
      ]);
      expect(result.overlongIndexes, [0]);
    });

    test('segment encore trop long après coupe : signalé', () {
      final result = SegmentBuilder.fromLrc([
        _line(0, '${'a' * 10}. ${'b' * 10}'),
        _line(60000, 'Suite'),
      ]);

      expect(result.segments.map((s) => s.text), [
        '${'a' * 10}.',
        'b' * 10,
        'Suite',
      ]);
      expect(result.overlongIndexes, [0, 1]);
    });

    test('résultat immuable', () {
      final result = SegmentBuilder.fromLrc([_line(0, 'A')]);

      expect(() => result.segments.clear(), throwsUnsupportedError);
      expect(() => result.overlongIndexes.add(1), throwsUnsupportedError);
    });
  });

  group('segmentIndexAt', () {
    final segments = SegmentBuilder.fromLrc([
      _line(1000, 'A'),
      _line(4000, 'B'),
      _line(9000, 'C'),
    ]).segments;

    test('liste vide : -1', () {
      expect(segmentIndexAt(_ms(5000), const []), -1);
    });

    test('avant le premier segment : -1', () {
      expect(segmentIndexAt(Duration.zero, segments), -1);
      expect(segmentIndexAt(_ms(999), segments), -1);
    });

    test('bornes exactes', () {
      expect(segmentIndexAt(_ms(1000), segments), 0);
      expect(segmentIndexAt(_ms(3999), segments), 0);
      expect(segmentIndexAt(_ms(4000), segments), 1);
      expect(segmentIndexAt(_ms(9000), segments), 2);
    });

    test('après le dernier segment : dernier index', () {
      expect(segmentIndexAt(_ms(14000), segments), 2);
      expect(segmentIndexAt(const Duration(hours: 1), segments), 2);
    });
  });
}
