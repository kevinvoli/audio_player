import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:audio_player/services/artwork_cache.dart';
import 'package:audio_player/widget/common/artwork_thumbnail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../factories/song_factory.dart';

final Uint8List onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  late Map<String, Completer<Uint8List?>> reads;
  late ArtworkBytesCache cache;

  setUp(() {
    reads = {};
    cache = ArtworkBytesCache(
      reader: (path) => (reads[path] ??= Completer<Uint8List?>()).future,
    );
  });

  Widget host(ArtworkThumbnail child) => MaterialApp(
    home: MediaQuery(
      data: const MediaQueryData(devicePixelRatio: 2),
      child: Scaffold(body: Center(child: child)),
    ),
  );

  testWidgets('placeholder tant que la pochette charge, puis image', (
    tester,
  ) async {
    final song = buildSong(path: '/m/a.mp3');
    await tester.pumpWidget(
      host(ArtworkThumbnail(song: song, size: 48, cache: cache)),
    );

    expect(find.byIcon(Icons.music_note), findsOneWidget);
    expect(find.byType(Image), findsNothing);

    reads['/m/a.mp3']!.complete(onePixelPng);
    await tester.pump();

    expect(find.byIcon(Icons.music_note), findsNothing);
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.gaplessPlayback, isTrue);
    final resized = image.image as ResizeImage;
    expect(resized.width, 96);
    expect(resized.height, 96);
  });

  testWidgets('morceau sans pochette : placeholder conservé', (tester) async {
    await tester.pumpWidget(
      host(
        ArtworkThumbnail(
          song: buildSong(path: '/m/a.mp3'),
          cache: cache,
        ),
      ),
    );

    reads['/m/a.mp3']!.complete(null);
    await tester.pump();

    expect(find.byIcon(Icons.music_note), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('pas de morceau : placeholder sans lecture', (tester) async {
    await tester.pumpWidget(host(ArtworkThumbnail(cache: cache)));

    expect(find.byIcon(Icons.music_note), findsOneWidget);
    expect(reads, isEmpty);
  });

  testWidgets('pochette déjà en cache : image dès la première frame', (
    tester,
  ) async {
    final cached = ArtworkBytesCache(reader: (_) async => onePixelPng);
    await tester.runAsync(() => cached.bytesFor('/m/a.mp3'));

    await tester.pumpWidget(
      host(
        ArtworkThumbnail(
          song: buildSong(path: '/m/a.mp3'),
          cache: cached,
        ),
      ),
    );

    expect(find.byType(Image), findsOneWidget);
    expect(find.byIcon(Icons.music_note), findsNothing);
  });

  testWidgets('changement de morceau : jamais la pochette du précédent', (
    tester,
  ) async {
    final a = buildSong(path: '/m/a.mp3');
    final b = buildSong(path: '/m/b.mp3');
    final other = Uint8List.fromList(onePixelPng);

    await tester.pumpWidget(host(ArtworkThumbnail(song: a, cache: cache)));
    reads['/m/a.mp3']!.complete(onePixelPng);
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);

    await tester.pumpWidget(host(ArtworkThumbnail(song: b, cache: cache)));

    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.music_note), findsOneWidget);

    reads['/m/b.mp3']!.complete(other);
    await tester.pump();
    await tester.pump();

    final image = tester.widget<Image>(find.byType(Image));
    final provider = (image.image as ResizeImage).imageProvider as MemoryImage;
    expect(provider.bytes, same(other));
  });

  testWidgets('même chemin : pas de nouvelle lecture ; autre chemin : oui', (
    tester,
  ) async {
    final a = buildSong(path: '/m/a.mp3');
    final b = buildSong(path: '/m/b.mp3');
    var calls = 0;
    final counting = ArtworkBytesCache(
      reader: (path) async {
        calls++;
        return null;
      },
    );

    await tester.pumpWidget(host(ArtworkThumbnail(song: a, cache: counting)));
    await tester.pumpWidget(
      host(
        ArtworkThumbnail(
          song: buildSong(path: a.path),
          size: 60,
          cache: counting,
        ),
      ),
    );
    expect(calls, 1);

    await tester.pumpWidget(host(ArtworkThumbnail(song: b, cache: counting)));
    expect(calls, 2);
  });
}
