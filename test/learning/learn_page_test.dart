import 'dart:async';
import 'dart:io';

import 'package:audio_player/learning/data/content_profile_changes.dart';
import 'package:audio_player/learning/models/content_profile.dart';
import 'package:audio_player/learning/pages/study_page.dart';
import 'package:audio_player/learning/pages/learn_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/player_harness.dart';
import '../helpers/widget_harness.dart';
import 'learning_profile_harness.dart';

void main() {
  late WidgetHarness h;
  final fixture = profileFixture;

  setUpAll(registerAudioFallbacks);

  setUp(() => h = WidgetHarness());

  tearDown(() => h.dispose());

  Future<void> showPage(WidgetTester tester, {double textScale = 1}) async {
    await pumpApp(tester, const LearnPage(), textScale: textScale);
    await settleDb(tester);
    await settleArtwork(tester);
  }

  Future<void> start(WidgetTester tester) async {
    useSmallScreen(tester);
    await fixture.setUp(tester);
  }

  Future<void> selectChip(WidgetTester tester, String label) async {
    final chip = find.widgetWithText(ChoiceChip, label);
    await tester.ensureVisible(chip);
    await tester.pump();
    await tester.tap(chip);
    await tester.pump();
  }

  FilledButton buttonOf(WidgetTester tester, String title) =>
      tester.widget<FilledButton>(
        find.descendant(
          of: find.widgetWithText(ListTile, title),
          matching: find.byType(FilledButton),
        ),
      );

  profileTestWidgets('page vide : explique comment créer un profil', (
    tester,
  ) async {
    await start(tester);
    await showPage(tester);

    expect(find.text('Aucun contenu à étudier'), findsOneWidget);
    expect(find.textContaining("Profil d'apprentissage…"), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
  });

  profileTestWidgets('page remplie : titre, détails et bouton Étudier', (
    tester,
  ) async {
    await start(tester);
    final a = fixture.song('a.mp3', title: 'Alpha', artist: 'Artiste A');
    final b = fixture.song('b.mp3', title: 'Bravo');
    await h.load(tester, [a, b]);
    await fixture.seed(tester, [
      ContentProfile(
        songPath: a.path,
        level: CefrLevel.b1,
        kind: ContentKind.music,
      ),
      ContentProfile(songPath: b.path, kind: ContentKind.speech),
    ]);
    await showPage(tester);

    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Artiste A · Anglais · B1 · Musique'), findsOneWidget);
    expect(find.text('Bravo'), findsOneWidget);
    expect(
      find.text('Artiste inconnu · Anglais · Non défini · Parole'),
      findsOneWidget,
    );
    expect(buttonOf(tester, 'Alpha').onPressed, isNotNull);
    expect(buttonOf(tester, 'Bravo').onPressed, isNotNull);
  });

  profileTestWidgets('filtre par niveau', (tester) async {
    await start(tester);
    final a = fixture.song('a.mp3', title: 'Alpha');
    final b = fixture.song('b.mp3', title: 'Bravo');
    final c = fixture.song('c.mp3', title: 'Charlie');
    await h.load(tester, [a, b, c]);
    await fixture.seed(tester, [
      ContentProfile(
        songPath: a.path,
        level: CefrLevel.a2,
        kind: ContentKind.music,
      ),
      ContentProfile(
        songPath: b.path,
        level: CefrLevel.c1,
        kind: ContentKind.music,
      ),
      ContentProfile(songPath: c.path, kind: ContentKind.speech),
    ]);
    await showPage(tester);

    await selectChip(tester, 'C1');
    expect(find.text('Bravo'), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);
    expect(find.text('Charlie'), findsNothing);

    await selectChip(tester, 'Non défini');
    expect(find.text('Charlie'), findsOneWidget);
    expect(find.text('Bravo'), findsNothing);

    await selectChip(tester, 'B2');
    expect(find.text('Aucun contenu pour ce niveau'), findsOneWidget);

    await selectChip(tester, 'Tous');
    expect(find.byType(ListTile), findsNWidgets(3));
  });

  profileTestWidgets('fichier absent : ligne grisée, Étudier désactivé', (
    tester,
  ) async {
    await start(tester);
    final present = fixture.song('a.mp3', title: 'Présent');
    final gone = fixture.song('b.mp3', title: 'Disparu');
    await h.load(tester, [present, gone]);
    await fixture.seed(tester, [
      ContentProfile(songPath: present.path, kind: ContentKind.music),
      ContentProfile(songPath: gone.path, kind: ContentKind.music),
    ]);
    File(gone.path).deleteSync();
    await showPage(tester);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Fichier introuvable'), findsOneWidget);
    expect(buttonOf(tester, 'Disparu').onPressed, isNull);
    expect(buttonOf(tester, 'Présent').onPressed, isNotNull);
    final tile = tester.widget<ListTile>(
      find.widgetWithText(ListTile, 'Disparu'),
    );
    expect(tile.enabled, isFalse);
  });

  profileTestWidgets(
    'morceau absent de la bibliothèque : nom de fichier, grisé',
    (tester) async {
      await start(tester);
      await fixture.seed(tester, [
        ContentProfile(
          songPath: fixture.missingPath('inconnu.mp3'),
          kind: ContentKind.speech,
        ),
      ]);
      await showPage(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('inconnu'), findsOneWidget);
      expect(find.textContaining('Absent de la bibliothèque'), findsOneWidget);
      expect(buttonOf(tester, 'inconnu').onPressed, isNull);
    },
  );

  profileTestWidgets('la liste suit créations, modifications et suppressions', (
    tester,
  ) async {
    await start(tester);
    final a = fixture.song('a.mp3', title: 'Alpha');
    await h.load(tester, [a]);
    await showPage(tester);
    expect(find.text('Aucun contenu à étudier'), findsOneWidget);

    unawaited(
      saveContentProfile(
        ContentProfile(songPath: a.path, kind: ContentKind.music),
      ),
    );
    await settleDb(tester);
    expect(find.text('Alpha'), findsOneWidget);
    expect(
      find.text('Artiste inconnu · Anglais · Non défini · Musique'),
      findsOneWidget,
    );

    unawaited(
      saveContentProfile(
        ContentProfile(
          songPath: a.path,
          level: CefrLevel.c2,
          kind: ContentKind.music,
        ),
      ),
    );
    await settleDb(tester);
    expect(
      find.text('Artiste inconnu · Anglais · C2 · Musique'),
      findsOneWidget,
    );

    unawaited(removeContentProfile(a.path));
    await settleDb(tester);
    expect(find.text('Alpha'), findsNothing);
    expect(find.text('Aucun contenu à étudier'), findsOneWidget);
  });

  profileTestWidgets('Étudier charge la file au morceau et lance la lecture', (
    tester,
  ) async {
    await start(tester);
    final a = fixture.song('a.mp3', title: 'Alpha');
    final b = fixture.song('b.mp3', title: 'Bravo');
    await h.load(tester, [a, b]);
    await fixture.seed(tester, [
      ContentProfile(songPath: b.path, kind: ContentKind.speech),
    ]);
    await showPage(tester);

    await tester.tap(find.text('Étudier'));
    await tester.runAsync(pumpEventQueue);
    await tester.pump();

    expect(h.service.currentSong?.path, b.path);
    expect(h.service.queue.value, hasLength(2));
    verify(() => h.player.play()).called(1);
    await tester.pump();
    expect(find.byType(StudyPage), findsOneWidget);
  });

  profileTestWidgets('double appui sur Étudier : une seule page d\'étude', (
    tester,
  ) async {
    await start(tester);
    final a = fixture.song('a.mp3', title: 'Alpha');
    await h.load(tester, [a]);
    await fixture.seed(tester, [
      ContentProfile(songPath: a.path, kind: ContentKind.speech),
    ]);
    await showPage(tester);
    clearInteractions(h.player);
    final gate = Completer<Duration?>();
    when(
      () => h.player.setAudioSources(
        any(),
        initialIndex: any(named: 'initialIndex'),
        initialPosition: any(named: 'initialPosition'),
        shuffleOrder: any(named: 'shuffleOrder'),
      ),
    ).thenAnswer((_) => gate.future);

    await tester.tap(find.text('Étudier'));
    await tester.runAsync(pumpEventQueue);
    await tester.tap(find.text('Étudier'));
    await tester.runAsync(pumpEventQueue);
    gate.complete(null);
    await tester.runAsync(pumpEventQueue);
    await tester.pump();
    await tester.pump();

    expect(find.byType(StudyPage, skipOffstage: false), findsOneWidget);
    verify(
      () => h.player.setAudioSources(
        any(),
        initialIndex: any(named: 'initialIndex'),
        initialPosition: any(named: 'initialPosition'),
        shuffleOrder: any(named: 'shuffleOrder'),
      ),
    ).called(1);
  });

  profileTestWidgets('erreur de lecture : message, puis Réessayer', (
    tester,
  ) async {
    await start(tester);
    final a = fixture.song('a.mp3', title: 'Alpha');
    await h.load(tester, [a]);
    await fixture.breakTable(tester);
    await showPage(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Profils indisponibles'), findsOneWidget);

    await fixture.restoreTable(
      tester,
      profiles: [ContentProfile(songPath: a.path, kind: ContentKind.music)],
    );
    await tester.tap(find.text('Réessayer'));
    await settleDb(tester);

    expect(find.text('Profils indisponibles'), findsNothing);
    expect(find.text('Alpha'), findsOneWidget);
  });

  profileTestWidgets('démontage : écouteur retiré, aucun setState tardif', (
    tester,
  ) async {
    await start(tester);
    await showPage(tester);
    expect(profileRevisionHasListeners, isTrue);

    await pumpApp(tester, const SizedBox());
    contentProfilesRevision.value++;
    await settleDb(tester);

    expect(tester.takeException(), isNull);
    expect(profileRevisionHasListeners, isFalse);
  });

  profileTestWidgets('démontage pendant la lecture : aucune erreur', (
    tester,
  ) async {
    await start(tester);
    await pumpApp(tester, const LearnPage());
    await pumpApp(tester, const SizedBox());
    await settleDb(tester);

    expect(tester.takeException(), isNull);
    expect(profileRevisionHasListeners, isFalse);
  });

  profileTestWidgets('rechargement en échec avec une liste : snackbar', (
    tester,
  ) async {
    await start(tester);
    final a = fixture.song('a.mp3', title: 'Alpha');
    await h.load(tester, [a]);
    await fixture.seed(tester, [
      ContentProfile(songPath: a.path, kind: ContentKind.music),
    ]);
    await showPage(tester);
    expect(find.text('Alpha'), findsOneWidget);

    await fixture.breakTable(tester);
    contentProfilesRevision.value++;
    await settleDb(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Actualisation des profils impossible'), findsOneWidget);
    expect(find.text('Alpha'), findsOneWidget);
  });

  profileTestWidgets('Étudier désactivé : sémantique sans action', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await start(tester);
    final gone = fixture.song('b.mp3', title: 'Disparu');
    await h.load(tester, [gone]);
    await fixture.seed(tester, [
      ContentProfile(songPath: gone.path, kind: ContentKind.music),
    ]);
    File(gone.path).deleteSync();
    await showPage(tester);

    final node = tester.getSemantics(
      find.bySemanticsLabel('Étudier « Disparu »'),
    );
    final data = node.getSemanticsData();
    // ignore: deprecated_member_use
    expect(data.hasFlag(SemanticsFlag.hasEnabledState), isTrue);
    // ignore: deprecated_member_use
    expect(data.hasFlag(SemanticsFlag.isEnabled), isFalse);
    expect(data.hasAction(SemanticsAction.tap), isFalse);
    handle.dispose();
  });

  profileTestWidgets(
    'fichier supprimé après le chargement : erreur de lecture',
    (tester) async {
      await start(tester);
      final a = fixture.song('a.mp3', title: 'Alpha');
      await h.load(tester, [a]);
      await fixture.seed(tester, [
        ContentProfile(songPath: a.path, kind: ContentKind.music),
      ]);
      await showPage(tester);
      File(a.path).deleteSync();
      when(
        () => h.player.setAudioSources(
          any(),
          initialIndex: any(named: 'initialIndex'),
          initialPosition: any(named: 'initialPosition'),
          shuffleOrder: any(named: 'shuffleOrder'),
        ),
      ).thenAnswer((_) => Future<Duration?>.error(playerException()));

      await tester.tap(find.text('Étudier'));
      await tester.runAsync(pumpEventQueue);
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Lecture impossible'), findsOneWidget);
      expect(find.byType(StudyPage), findsNothing);
    },
  );

  profileTestWidgets('restauration de la file : indicateur de chargement', (
    tester,
  ) async {
    await start(tester);
    final a = fixture.song('a.mp3', title: 'Alpha');
    await h.load(tester, [a]);
    await fixture.seed(tester, [
      ContentProfile(songPath: a.path, kind: ContentKind.music),
    ]);
    await showPage(tester);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    unawaited(h.service.restoreSession());
    await tester.pump(Duration.zero);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);

    await tester.runAsync(pumpEventQueue);
    await tester.pump();
    await settleDb(tester);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  group('guidelines', () {
    Future<void> seedMixed(WidgetTester tester) async {
      final present = fixture.song('a.mp3', title: 'Présent');
      final gone = fixture.song('b.mp3', title: 'Disparu');
      await h.load(tester, [present, gone]);
      await fixture.seed(tester, [
        ContentProfile(
          songPath: present.path,
          level: CefrLevel.b1,
          kind: ContentKind.music,
        ),
        ContentProfile(songPath: gone.path, kind: ContentKind.speech),
        ContentProfile(
          songPath: fixture.missingPath('hors.mp3'),
          kind: ContentKind.speech,
        ),
      ]);
      File(gone.path).deleteSync();
    }

    profileTestWidgets('page remplie avec lignes grisées', (tester) async {
      final handle = tester.ensureSemantics();
      await start(tester);
      await seedMixed(tester);
      await showPage(tester);

      await expectGuidelines(tester);
      handle.dispose();
    });

    profileTestWidgets('page vide', (tester) async {
      final handle = tester.ensureSemantics();
      await start(tester);
      await showPage(tester);

      await expectGuidelines(tester);
      handle.dispose();
    });

    profileTestWidgets('texte à 200 % : page remplie sans débordement', (
      tester,
    ) async {
      await start(tester);
      await seedMixed(tester);
      await showPage(tester, textScale: 2);

      expect(tester.takeException(), isNull);
    });

    profileTestWidgets('texte à 200 % : page vide sans débordement', (
      tester,
    ) async {
      await start(tester);
      await showPage(tester, textScale: 2);

      expect(tester.takeException(), isNull);
    });
  });
}
