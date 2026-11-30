import 'package:audio_player/model/ab_loop.dart';
import 'package:audio_player/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatDuration', () {
    const cases = <String, (Duration, String)>{
      'zéro': (Duration.zero, '00:00'),
      '59 secondes': (Duration(seconds: 59), '00:59'),
      '1 minute': (Duration(minutes: 1), '01:00'),
      '59 min 59 s': (Duration(minutes: 59, seconds: 59), '59:59'),
      '60 minutes': (Duration(minutes: 60), '1:00:00'),
      '65 minutes': (Duration(minutes: 65), '1:05:00'),
      '10 h 3 min 7 s': (
        Duration(hours: 10, minutes: 3, seconds: 7),
        '10:03:07',
      ),
      'millisecondes tronquées': (
        Duration(seconds: 1, milliseconds: 999),
        '00:01',
      ),
      'sous la seconde': (Duration(milliseconds: 999), '00:00'),
    };

    for (final entry in cases.entries) {
      test(entry.key, () {
        expect(formatDuration(entry.value.$1), entry.value.$2);
      });
    }

    test('durée négative : 00:00', () {
      expect(formatDuration(const Duration(seconds: -5)), '00:00');
      expect(formatDuration(const Duration(hours: -2)), '00:00');
    });

    test('toujours deux chiffres pour minutes et secondes', () {
      expect(
        formatDuration(const Duration(seconds: 5)),
        matches(r'^\d\d:\d\d$'),
      );
      expect(
        formatDuration(const Duration(hours: 1, seconds: 5)),
        matches(r'^\d+:\d\d:\d\d$'),
      );
    });
  });

  group('durationSemantics', () {
    const cases = <String, (Duration, Duration, String)>{
      'minutes sans zéro de tête': (
        Duration(minutes: 1, seconds: 23),
        Duration(minutes: 3, seconds: 45),
        '1:23 sur 3:45',
      ),
      'zéro': (Duration.zero, Duration(seconds: 59), '0:00 sur 0:59'),
      'dizaines de minutes': (
        Duration(minutes: 12, seconds: 5),
        Duration(minutes: 59, seconds: 59),
        '12:05 sur 59:59',
      ),
      'au-delà d\'une heure': (
        Duration(hours: 1, minutes: 2, seconds: 5),
        Duration(hours: 2, minutes: 30),
        '1:02:05 sur 2:30:00',
      ),
      'millisecondes tronquées': (
        Duration(seconds: 1, milliseconds: 999),
        Duration(seconds: 5),
        '0:01 sur 0:05',
      ),
    };

    for (final entry in cases.entries) {
      test(entry.key, () {
        final (position, total, expected) = entry.value;
        expect(durationSemantics(position, total), expected);
      });
    }

    test('durées négatives : 0:00', () {
      expect(
        durationSemantics(const Duration(seconds: -5), Duration.zero),
        '0:00 sur 0:00',
      );
    });
  });

  group('pluralize', () {
    test('0 et 1 : singulier', () {
      expect(pluralize(0, 'morceau', 'morceaux'), '0 morceau');
      expect(pluralize(1, 'morceau', 'morceaux'), '1 morceau');
    });

    test('2 et plus : pluriel explicite', () {
      expect(pluralize(2, 'morceau', 'morceaux'), '2 morceaux');
      expect(pluralize(120, 'morceau', 'morceaux'), '120 morceaux');
    });

    test('pluriel par défaut : singulier + s', () {
      expect(pluralize(1, 'playlist'), '1 playlist');
      expect(pluralize(3, 'playlist'), '3 playlists');
    });
  });

  group('pluralWord', () {
    test('sans le nombre', () {
      expect(pluralWord(1, 'chargé'), 'chargé');
      expect(pluralWord(4, 'chargé'), 'chargés');
      expect(pluralWord(4, 'morceau', 'morceaux'), 'morceaux');
    });
  });

  group('formatSpeed', () {
    test('virgule décimale et signe ×', () {
      expect(formatSpeed(0.5), '0,5×');
      expect(formatSpeed(0.75), '0,75×');
      expect(formatSpeed(1.0), '1×');
      expect(formatSpeed(1.25), '1,25×');
      expect(formatSpeed(1.5), '1,5×');
      expect(formatSpeed(2.0), '2×');
    });
  });

  group('formatAbLoop', () {
    test('sans boucle', () {
      expect(formatAbLoop(null), 'Aucune boucle');
    });

    test('point A seul : B non posé', () {
      const loop = AbLoop(start: Duration(minutes: 1, seconds: 23));

      expect(formatAbLoop(loop), 'A 01:23 – B non posé');
    });

    test('A et B', () {
      const loop = AbLoop(
        start: Duration(minutes: 1, seconds: 23),
        end: Duration(minutes: 2, seconds: 10),
      );

      expect(formatAbLoop(loop), 'A 01:23 – B 02:10');
    });
  });
}
