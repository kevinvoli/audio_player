import 'dart:async';
import 'dart:io';

import 'package:audio_player/database/database_helper.dart';
import 'package:audio_player/database/playlist_dao.dart';
import 'package:audio_player/pages/playlist_detail_page.dart';
import 'package:audio_player/widget/common/queue_actions.dart';
import 'package:audio_player/widget/common/song_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../factories/song_factory.dart';
import '../helpers/audio_fixtures.dart';
import '../helpers/database_fixture.dart';
import '../helpers/player_harness.dart';
import '../helpers/widget_harness.dart';

void main() {
  late WidgetHarness h;
  late List<String> paths;

  setUpAll(registerAudioFallbacks);

  setUp(() => h = WidgetHarness());

  tearDown(() async {
    await h.dispose();
    await DatabaseHelper.resetForTest();
  });

  Future<void> pumpDetail(WidgetTester tester) async {
    useSmallScreen(tester);
    await openInMemoryDatabase(tester);
    final dir = Directory.systemTemp.createTempSync('playlist_detail_test_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final id = await tester.runAsync(() async {
      final created = await PlaylistDao.createPlaylist('Route');
      paths = [];
      for (final title in ['Alpha', 'Bravo']) {
        final file = await writeBytes(
          dir,
          '$title.wav',
          buildWav(title: title),
        );
        paths.add(file.path);
        await PlaylistDao.addSong(created, file.path);
      }
      return created;
    });
    await pumpApp(tester, PlaylistDetailPage(playlistId: id!));
    for (var i = 0; i < 100 && find.byType(SongTile).evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    expect(find.byType(SongTile), findsNWidgets(2));
  }

  Future<void> openMenu(WidgetTester tester, String title) async {
    await tester.tap(find.byTooltip('Options de « $title »'));
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String title, String label) async {
    await openMenu(tester, title);
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
    await settleService(tester);
  }

  testWidgets('chaque morceau a un menu « ⋮ » nommé, cible de 48 dp', (
    tester,
  ) async {
    await pumpDetail(tester);

    for (final title in ['Alpha', 'Bravo']) {
      expect(
        tester.getSize(find.byTooltip('Options de « $title »')),
        const Size(48, 48),
      );
    }
  });

  testWidgets('le menu propose « Lire ensuite » et « Ajouter à la file »', (
    tester,
  ) async {
    await pumpDetail(tester);

    await openMenu(tester, 'Alpha');

    expect(find.text('Lire ensuite'), findsOneWidget);
    expect(find.text('Ajouter à la file'), findsOneWidget);
    expect(find.byType(PopupMenuItem<QueueAction>), findsNWidgets(2));
  });

  testWidgets('« Lire ensuite » : inséré après le courant, avec message', (
    tester,
  ) async {
    await pumpDetail(tester);
    final loaded = buildSongs(2);
    await h.load(tester, loaded);
    clearInteractions(h.player);

    await choose(tester, 'Alpha', 'Lire ensuite');

    expect(find.text('« Alpha » sera lu ensuite'), findsOneWidget);
    expect(h.service.queue.value.map((s) => s.path), [
      loaded[0].path,
      paths[0],
      loaded[1].path,
    ]);
    verify(() => h.player.insertAudioSource(1, any())).called(1);
  });

  testWidgets('« Ajouter à la file » : ajouté en fin, avec message', (
    tester,
  ) async {
    await pumpDetail(tester);
    final loaded = buildSongs(2);
    await h.load(tester, loaded);

    await choose(tester, 'Bravo', 'Ajouter à la file');

    expect(find.text("« Bravo » ajouté à la file d'attente"), findsOneWidget);
    expect(h.service.queue.value.map((s) => s.path), [
      loaded[0].path,
      loaded[1].path,
      paths[1],
    ]);
  });

  testWidgets('file vide : le morceau devient la file, sans lecture', (
    tester,
  ) async {
    await pumpDetail(tester);

    await choose(tester, 'Alpha', 'Lire ensuite');

    expect(h.service.queue.value.map((s) => s.path), [paths[0]]);
    verifyNever(() => h.player.play());
  });

  testWidgets('rejouer l’action ne duplique pas le morceau', (tester) async {
    await pumpDetail(tester);
    await h.load(tester, buildSongs(2));

    await choose(tester, 'Alpha', 'Ajouter à la file');
    await choose(tester, 'Alpha', 'Ajouter à la file');

    expect(
      h.service.queue.value.where((s) => s.path == paths[0]),
      hasLength(1),
    );
  });

  testWidgets('menu désactivé pendant la restauration de la session', (
    tester,
  ) async {
    await pumpDetail(tester);
    await h.load(tester, buildSongs(2));

    unawaited(h.service.restoreSession());
    await tester.pump();

    final menus = tester.widgetList<PopupMenuButton<QueueAction>>(
      find.byType(PopupMenuButton<QueueAction>),
    );
    expect(menus, hasLength(2));
    expect(menus.every((menu) => !menu.enabled), isTrue);
    await tester.tap(find.byTooltip('Options de « Alpha »'));
    await tester.pumpAndSettle();
    expect(find.text('Lire ensuite'), findsNothing);
  });

  testWidgets('menu actif hors restauration', (tester) async {
    await pumpDetail(tester);

    final menus = tester.widgetList<PopupMenuButton<QueueAction>>(
      find.byType(PopupMenuButton<QueueAction>),
    );
    expect(menus.every((menu) => menu.enabled), isTrue);
  });
}
