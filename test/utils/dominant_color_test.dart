import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:audio_player/utils/dominant_color.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List rgbaBuffer(List<(int, int, int, int)> pixels) => Uint8List.fromList([
  for (final (r, g, b, a) in pixels) ...[r, g, b, a],
]);

Future<Uint8List> pngOf(Color color, {int size = 200}) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    ui.Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
    ui.Paint()..color = color,
  );
  final image = await recorder.endRecording().toImage(size, size);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  group('dominantColorFromRgba', () {
    test('couleur unie : cette couleur', () {
      final rgba = rgbaBuffer(List.filled(16, (200, 40, 40, 255)));

      expect(
        dominantColorFromRgba(rgba),
        const Color.fromARGB(255, 200, 40, 40),
      );
    });

    test('bucket majoritaire retenu, moyenne de ses pixels', () {
      final rgba = rgbaBuffer([
        ...List.filled(6, (20, 30, 200, 255)),
        ...List.filled(2, (30, 30, 210, 255)),
        ...List.filled(3, (250, 10, 10, 255)),
      ]);

      // (20,30,200) et (30,30,210) partagent un bucket de 3 bits : la moyenne
      // de ses huit pixels est retenue, pas les trois rouges.
      expect(
        dominantColorFromRgba(rgba),
        const Color.fromARGB(255, 23, 30, 203),
      );
    });

    test('bucket de 3 bits : couleurs proches fusionnées', () {
      final rgba = rgbaBuffer([
        ...List.filled(3, (100, 40, 40, 255)),
        ...List.filled(3, (120, 60, 60, 255)),
        ...List.filled(4, (200, 200, 40, 255)),
      ]);

      expect(
        dominantColorFromRgba(rgba),
        const Color.fromARGB(255, 110, 50, 50),
      );
    });

    test('pixels très sombres ou très clairs ignorés pour le choix', () {
      final rgba = rgbaBuffer([
        ...List.filled(20, (5, 5, 5, 255)),
        ...List.filled(20, (250, 250, 250, 255)),
        ...List.filled(2, (10, 120, 10, 255)),
      ]);

      expect(
        dominantColorFromRgba(rgba),
        const Color.fromARGB(255, 10, 120, 10),
      );
    });

    test('image entièrement noire ou blanche : repli sur tous les pixels', () {
      expect(
        dominantColorFromRgba(rgbaBuffer(List.filled(8, (0, 0, 0, 255)))),
        const Color.fromARGB(255, 0, 0, 0),
      );
      expect(
        dominantColorFromRgba(rgbaBuffer(List.filled(8, (255, 255, 255, 255)))),
        const Color.fromARGB(255, 255, 255, 255),
      );
    });

    test('pixels transparents ignorés', () {
      final rgba = rgbaBuffer([
        ...List.filled(10, (255, 255, 255, 0)),
        ...List.filled(2, (10, 120, 10, 255)),
      ]);

      expect(
        dominantColorFromRgba(rgba),
        const Color.fromARGB(255, 10, 120, 10),
      );
    });

    test('aucun pixel opaque ou buffer vide : null', () {
      expect(dominantColorFromRgba(Uint8List(0)), isNull);
      expect(
        dominantColorFromRgba(rgbaBuffer(List.filled(4, (1, 2, 3, 100)))),
        isNull,
      );
    });

    test('octets de fin incomplets ignorés', () {
      final rgba = Uint8List.fromList([9, 9, 9, 255, 1, 2]);

      expect(dominantColorFromRgba(rgba), const Color.fromARGB(255, 9, 9, 9));
    });
  });

  group('tuneForDarkBackground', () {
    test('couleur claire : assombrie', () {
      final tuned = tuneForDarkBackground(const Color(0xFFFFE08A));

      expect(HSLColor.fromColor(tuned).lightness, lessThanOrEqualTo(0.5));
    });

    test('couleur teintée mais terne : resaturée', () {
      final tuned = tuneForDarkBackground(
        const Color.fromARGB(255, 110, 100, 90),
      );

      expect(HSLColor.fromColor(tuned).saturation, greaterThanOrEqualTo(0.39));
    });

    test('gris : pas de teinte ajoutée', () {
      final tuned = tuneForDarkBackground(
        const Color.fromARGB(255, 120, 120, 120),
      );

      expect(tuned.r, closeTo(tuned.g, 0.01));
      expect(tuned.g, closeTo(tuned.b, 0.01));
    });

    test('couleur déjà sombre et saturée : inchangée', () {
      const color = Color.fromARGB(255, 120, 20, 30);

      final tuned = tuneForDarkBackground(color);

      expect(tuned.r, closeTo(color.r, 0.01));
      expect(tuned.g, closeTo(color.g, 0.01));
      expect(tuned.b, closeTo(color.b, 0.01));
    });
  });

  group('extractDominantColor', () {
    testWidgets('image rouge synthétique : teinte rouge', (tester) async {
      final color = await tester.runAsync(() async {
        final png = await pngOf(const Color(0xFFC81E1E));
        return extractDominantColor(png);
      });

      final hsl = HSLColor.fromColor(color!);
      expect(hsl.hue, anyOf(lessThan(10), greaterThan(350)));
      expect(hsl.lightness, lessThanOrEqualTo(0.5));
    });

    testWidgets('image bleue synthétique : teinte bleue', (tester) async {
      final color = await tester.runAsync(() async {
        final png = await pngOf(const Color(0xFF1E32DC));
        return extractDominantColor(png);
      });

      expect(HSLColor.fromColor(color!).hue, closeTo(231, 12));
    });

    testWidgets('octets invalides ou vides : null', (tester) async {
      final results = await tester.runAsync(
        () async => [
          await extractDominantColor(Uint8List.fromList([1, 2, 3, 4, 5])),
          await extractDominantColor(Uint8List(0)),
        ],
      );

      expect(results, [null, null]);
    });
  });
}
