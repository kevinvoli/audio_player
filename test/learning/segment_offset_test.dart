import 'package:audio_player/learning/models/segment.dart';
import 'package:audio_player/learning/services/segment_builder.dart';
import 'package:audio_player/learning/services/segment_offset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Duration ms(int value) => Duration(milliseconds: value);

Segment seg(int index, int startMs, int endMs, {String? text}) => Segment(
  index: index,
  start: ms(startMs),
  end: ms(endMs),
  text: text ?? 'Phrase $index',
  source: SegmentSource.lrc,
);

void main() {
  group('applySegmentOffset', () {
    final base = [seg(0, 0, 4000), seg(1, 4000, 8000), seg(2, 8000, 12000)];

    test('décalage positif : début et fin avancent', () {
      final result = applySegmentOffset(base, ms(200), total: ms(12000));

      expect(
        [for (final s in result) s.start.inMilliseconds],
        [200, 4200, 8200],
      );
      expect(
        [for (final s in result) s.end.inMilliseconds],
        [4200, 8200, 12000],
      );
    });

    test('décalage négatif : borné à zéro', () {
      final result = applySegmentOffset(base, ms(-500), total: ms(12000));

      expect(result.first.start, Duration.zero);
      expect(result.first.end, ms(3500));
      expect(result[1].start, ms(3500));
    });

    test('décalage nul : segments identiques', () {
      expect(applySegmentOffset(base, Duration.zero, total: ms(12000)), base);
    });

    test('sans durée connue : pas de borne supérieure', () {
      final result = applySegmentOffset(base, ms(500));

      expect(result.last.end, ms(12500));
    });

    test('segment dégénéré retiré, index renumérotés', () {
      final tail = [seg(0, 0, 4000), seg(1, 4000, 4300), seg(2, 4300, 4600)];

      final result = applySegmentOffset(tail, ms(500), total: ms(4600));

      expect([for (final s in result) s.index], [0, 1]);
      expect(result.last.end, ms(4600));
    });

    test('plafonne la fin du dernier segment seulement', () {
      final long = [seg(0, 0, 40000), seg(1, 40000, 200000)];

      final result = applySegmentOffset(long, Duration.zero, total: ms(200000));

      expect(result.first.end, ms(40000));
      expect(result.last.end, ms(40000) + SegmentBuilder.maxDuration);
    });

    test('conserve texte, traduction et source', () {
      final source = [
        Segment(
          index: 0,
          start: Duration.zero,
          end: ms(2000),
          text: 'Hello',
          translation: 'Bonjour',
          source: SegmentSource.manual,
        ),
      ];

      final result = applySegmentOffset(source, ms(100));

      expect(result.single.text, 'Hello');
      expect(result.single.translation, 'Bonjour');
      expect(result.single.source, SegmentSource.manual);
    });

    test('liste vide', () {
      expect(applySegmentOffset(const [], ms(100)), isEmpty);
    });
  });

  group('SegmentOffsetStore', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('valeur absente : zéro', () async {
      expect(await SegmentOffsetStore.read('a.mp3'), Duration.zero);
    });

    test('écrit et relit par morceau', () async {
      await SegmentOffsetStore.write('a.mp3', ms(150));
      await SegmentOffsetStore.write('b.mp3', ms(-50));

      expect(await SegmentOffsetStore.read('a.mp3'), ms(150));
      expect(await SegmentOffsetStore.read('b.mp3'), ms(-50));
      expect(await SegmentOffsetStore.read('c.mp3'), Duration.zero);
    });

    test('zéro supprime l\'entrée puis la clé', () async {
      await SegmentOffsetStore.write('a.mp3', ms(150));
      await SegmentOffsetStore.write('b.mp3', ms(50));

      await SegmentOffsetStore.write('a.mp3', Duration.zero);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('learning_segment_offsets'), '{"b.mp3":50}');

      await SegmentOffsetStore.write('b.mp3', Duration.zero);
      expect(prefs.containsKey('learning_segment_offsets'), isFalse);
    });

    test('valeur hors bornes ramenée à ± 500 ms', () async {
      await SegmentOffsetStore.write('a.mp3', ms(9000));

      expect(await SegmentOffsetStore.read('a.mp3'), ms(500));
    });

    test('JSON corrompu ignoré', () async {
      SharedPreferences.setMockInitialValues({
        'learning_segment_offsets': '{pas du json',
      });

      expect(await SegmentOffsetStore.read('a.mp3'), Duration.zero);
      await SegmentOffsetStore.write('a.mp3', ms(100));
      expect(await SegmentOffsetStore.read('a.mp3'), ms(100));
    });

    test('structure inattendue ignorée', () async {
      SharedPreferences.setMockInitialValues({
        'learning_segment_offsets': '[1,2]',
      });

      expect(await SegmentOffsetStore.read('a.mp3'), Duration.zero);
    });
  });
}
