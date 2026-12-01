import 'dart:async';

import 'package:audio_player/model/song.dart';
import 'package:audio_player/widget/common/queue_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../factories/song_factory.dart';
import '../../helpers/player_harness.dart';
import '../../helpers/widget_harness.dart';

void main() {
  late WidgetHarness h;
  late BuildContext context;

  final newSong = buildSong(path: '/musique/nouveau.mp3', title: 'Nouveau');

  setUpAll(registerAudioFallbacks);

  setUp(() => h = WidgetHarness());

  tearDown(() => h.dispose());

  Future<List<Song>> pumpWith(WidgetTester tester, {int index = 0}) async {
    final songs = buildSongs(3);
    await h.load(tester, songs, index: index);
    await pumpApp(
      tester,
      Scaffold(
        body: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    clearInteractions(h.player);
    return songs;
  }

  Future<void> apply(WidgetTester tester, QueueAction action, Song song) async {
    unawaited(applyQueueAction(context, h.service, action, song));
    await settleService(tester);
  }

  test('entrées de menu : « Lire ensuite » puis « Ajouter à la file »', () {
    final items = queueActionMenuItems().cast<PopupMenuItem<QueueAction>>();

    expect(items.map((item) => item.value), QueueAction.values);
    expect(items.map((item) => (item.child! as Text).data), [
      'Lire ensuite',
      'Ajouter à la file',
    ]);
  });

  group('morceau absent de la file', () {
    testWidgets('« Lire ensuite » : inséré après le courant, avec message', (
      tester,
    ) async {
      final songs = await pumpWith(tester);

      await apply(tester, QueueAction.playNext, newSong);

      expect(find.text('« Nouveau » sera lu ensuite'), findsOneWidget);
      expect(h.service.queue.value, [songs[0], newSong, songs[1], songs[2]]);
      verify(() => h.player.insertAudioSource(1, any())).called(1);
    });

    testWidgets('« Ajouter à la file » : ajouté en fin, avec message', (
      tester,
    ) async {
      final songs = await pumpWith(tester);

      await apply(tester, QueueAction.addToQueue, newSong);

      expect(
        find.text("« Nouveau » ajouté à la file d'attente"),
        findsOneWidget,
      );
      expect(h.service.queue.value, [...songs, newSong]);
    });

    testWidgets('rejouée : un seul exemplaire dans la file', (tester) async {
      await pumpWith(tester);

      await apply(tester, QueueAction.playNext, newSong);
      await apply(tester, QueueAction.playNext, newSong);

      expect(h.service.queue.value.where((s) => s == newSong), hasLength(1));
      expect(find.text('« Nouveau » sera lu ensuite'), findsOneWidget);
      verify(() => h.player.insertAudioSource(any(), any())).called(1);
    });

    testWidgets("insertion refusée par le player : message d'échec", (
      tester,
    ) async {
      await pumpWith(tester);
      when(
        () => h.player.insertAudioSource(any(), any()),
      ).thenAnswer((_) => Future<void>.error(platformException()));
      final queue = h.service.queue.value;

      await apply(tester, QueueAction.addToQueue, newSong);

      expect(
        find.text("Impossible d'ajouter « Nouveau » à la file"),
        findsOneWidget,
      );
      expect(h.service.queue.value, same(queue));
    });
  });

  group('morceau courant', () {
    for (final action in QueueAction.values) {
      testWidgets('${action.label} : « est en cours de lecture »', (
        tester,
      ) async {
        final songs = await pumpWith(tester, index: 1);

        await apply(tester, action, songs[1]);

        expect(
          find.text('« Titre 1 » est en cours de lecture'),
          findsOneWidget,
        );
        verifyNever(() => h.player.insertAudioSource(any(), any()));
        verifyNever(() => h.player.moveAudioSource(any(), any()));
      });

      testWidgets('${action.label} : un autre exemplaire du même fichier', (
        tester,
      ) async {
        final songs = await pumpWith(tester, index: 1);

        await apply(tester, action, buildSong(path: songs[1].path));

        expect(find.textContaining('est en cours de lecture'), findsOneWidget);
      });
    }
  });

  group('message', () {
    testWidgets('court : 2 secondes', (tester) async {
      await pumpWith(tester);

      await apply(tester, QueueAction.playNext, newSong);

      expect(
        tester.widget<SnackBar>(find.byType(SnackBar)).duration,
        const Duration(seconds: 2),
      );
    });

    testWidgets('un nouveau message remplace le précédent', (tester) async {
      await pumpWith(tester);

      await apply(tester, QueueAction.playNext, newSong);
      await apply(tester, QueueAction.addToQueue, buildSong(path: '/m/b.mp3'));

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('« Nouveau » sera lu ensuite'), findsNothing);
    });
  });
}
