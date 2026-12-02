import 'package:audio_player/utils/lrc_parser.dart';
import 'package:audio_player/utils/timeline_search.dart';
import 'package:audio_player/widget/player/lyrics_view.dart';
import 'package:flutter_test/flutter_test.dart';

Duration _s(int seconds) => Duration(seconds: seconds);

void main() {
  group('lastIndexAtOrBefore', () {
    final starts = [_s(1), _s(3), _s(3), _s(8)];

    int at(Duration position) =>
        lastIndexAtOrBefore<Duration>(starts, position, (d) => d);

    test('liste vide : -1', () {
      expect(lastIndexAtOrBefore<Duration>(const [], _s(5), (d) => d), -1);
    });

    test('avant le premier élément : -1', () {
      expect(at(Duration.zero), -1);
      expect(at(const Duration(milliseconds: 999)), -1);
    });

    test("borne exacte : inclut l'élément", () {
      expect(at(_s(1)), 0);
      expect(at(_s(8)), 3);
    });

    test('entre deux éléments : le précédent', () {
      expect(at(_s(5)), 2);
    });

    test('après le dernier : dernier index', () {
      expect(at(_s(100)), 3);
    });
  });

  group('lyricIndexAt', () {
    const lyrics = [
      LrcLine(timestamp: Duration(seconds: 2), text: 'a'),
      LrcLine(timestamp: Duration(seconds: 6), text: 'b'),
    ];

    test('conserve son comportement', () {
      expect(lyricIndexAt(_s(1), lyrics), -1);
      expect(lyricIndexAt(_s(2), lyrics), 0);
      expect(lyricIndexAt(_s(5), lyrics), 0);
      expect(lyricIndexAt(_s(6), lyrics), 1);
      expect(lyricIndexAt(_s(60), lyrics), 1);
      expect(lyricIndexAt(Duration.zero, const []), -1);
    });
  });
}
