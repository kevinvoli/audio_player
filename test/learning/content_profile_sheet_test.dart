import 'package:audio_player/learning/learning_settings.dart';
import 'package:audio_player/learning/models/content_profile.dart';
import 'package:audio_player/learning/widgets/content_profile_sheet.dart';
import 'package:audio_player/model/song.dart';
import 'package:audio_player/widget/library/song_row_trailing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/widget_harness.dart';
import 'learning_profile_harness.dart';

void main() {
  final fixture = profileFixture;
  late Song song;

  Future<void> openSheet(
    WidgetTester tester, {
    ContentProfile Function(String path)? existing,
    double textScale = 1,
  }) async {
    useSmallScreen(tester);
    await fixture.setUp(tester);
    song = Song(path: fixture.missingPath('a.mp3'), title: 'Alpha');
    if (existing != null) await fixture.seed(tester, [existing(song.path)]);
    await pumpApp(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => showContentProfileSheet(context, song),
              child: const Text('Ouvrir'),
            ),
          ),
        ),
      ),
      textScale: textScale,
    );
    await tester.tap(find.text('Ouvrir'));
    await settleDb(tester);
    await tester.pumpAndSettle();
  }

  profileTestWidgets('création : valeurs par défaut puis enregistrement', (
    tester,
  ) async {
    await openSheet(tester);

    expect(find.text("Profil d'apprentissage"), findsOneWidget);
    expect(find.text('Anglais'), findsOneWidget);
    expect(find.text('Non défini'), findsOneWidget);
    expect(find.text('Supprimer le profil'), findsNothing);

    await tester.tap(find.text('Parole'));
    await tester.pump();
    await tester.tap(find.text('Enregistrer'));
    await settleDb(tester);
    await tester.pumpAndSettle();

    expect(find.text('Enregistrer'), findsNothing);
    expect(find.text('Profil enregistré'), findsOneWidget);
    expect(
      await fixture.read(tester, song.path),
      ContentProfile(songPath: song.path, kind: ContentKind.speech),
    );
  });

  profileTestWidgets('création avec un niveau choisi', (tester) async {
    await openSheet(tester);

    await tester.tap(find.byType(DropdownButtonFormField<CefrLevel?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('B2').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await settleDb(tester);
    await tester.pumpAndSettle();

    expect((await fixture.read(tester, song.path))?.level, CefrLevel.b2);
  });

  profileTestWidgets('modification : feuille préremplie puis mise à jour', (
    tester,
  ) async {
    await openSheet(
      tester,
      existing: (path) => ContentProfile(
        songPath: path,
        language: 'es',
        level: CefrLevel.c1,
        kind: ContentKind.speech,
      ),
    );

    expect(find.text('Espagnol'), findsOneWidget);
    expect(find.text('C1'), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Parole'))
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Musique'))
          .selected,
      isFalse,
    );
    expect(find.text('Supprimer le profil'), findsOneWidget);

    await tester.tap(find.text('Musique'));
    await tester.pump();
    await tester.tap(find.text('Enregistrer'));
    await settleDb(tester);
    await tester.pumpAndSettle();

    expect(
      await fixture.read(tester, song.path),
      ContentProfile(
        songPath: song.path,
        language: 'es',
        level: CefrLevel.c1,
        kind: ContentKind.music,
      ),
    );
  });

  profileTestWidgets('suppression du profil existant', (tester) async {
    await openSheet(
      tester,
      existing: (path) =>
          ContentProfile(songPath: path, kind: ContentKind.music),
    );

    await tester.tap(find.text('Supprimer le profil'));
    await settleDb(tester);
    await tester.pumpAndSettle();

    expect(find.text('Profil supprimé'), findsOneWidget);
    expect(await fixture.read(tester, song.path), isNull);
  });

  profileTestWidgets('lecture impossible : message, feuille non ouverte', (
    tester,
  ) async {
    useSmallScreen(tester);
    await fixture.setUp(tester);
    await fixture.breakTable(tester);
    final song = Song(path: fixture.missingPath('a.mp3'), title: 'Alpha');
    await pumpApp(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () => showContentProfileSheet(context, song),
            child: const Text('Ouvrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Ouvrir'));
    await settleDb(tester);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text("Profil d'apprentissage indisponible"), findsOneWidget);
    expect(find.text('Enregistrer'), findsNothing);
  });

  profileTestWidgets('écriture impossible : message, feuille conservée', (
    tester,
  ) async {
    await openSheet(tester);
    await fixture.breakTable(tester);

    await tester.tap(find.text('Enregistrer'));
    await settleDb(tester);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      find.descendant(
        of: find.byType(ContentProfileSheet),
        matching: find.text('Enregistrement impossible'),
      ),
      findsOneWidget,
    );
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Enregistrer'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Enregistrer'),
          )
          .onPressed,
      isNotNull,
    );
  });

  profileTestWidgets('écriture impossible, feuille en cours de fermeture : '
      'snackbar', (tester) async {
    await openSheet(tester);
    await fixture.breakTable(tester);

    await tester.tap(find.text('Enregistrer'));
    await tester.pump();
    // La poignée ferme la feuille sans passer par PopScope.
    Navigator.of(tester.element(find.byType(ContentProfileSheet))).pop();
    await tester.pump();
    await settleDb(tester);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(ContentProfileSheet), findsNothing);
    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.text('Enregistrement impossible'),
      ),
      findsOneWidget,
    );
  });

  profileTestWidgets('langue par défaut : celle du réglage', (tester) async {
    learningTargetLang.value = 'es';
    try {
      await openSheet(tester);

      expect(find.text('Espagnol'), findsOneWidget);
      expect(find.text('Anglais'), findsNothing);
    } finally {
      learningTargetLang.value = defaultTargetLanguage;
    }
  });

  profileTestWidgets('type : libellé visible et groupe nommé', (tester) async {
    final handle = tester.ensureSemantics();
    await openSheet(tester);

    expect(find.text('Type'), findsOneWidget);
    expect(find.bySemanticsLabel('Type'), findsOneWidget);
    handle.dispose();
  });

  profileTestWidgets('écriture en cours : la feuille ne se ferme pas', (
    tester,
  ) async {
    await openSheet(tester);

    await tester.tap(find.text('Enregistrer'));
    await tester.pump();

    final scope = tester.widget<PopScope>(
      find.descendant(
        of: find.byType(ContentProfileSheet),
        matching: find.byType(PopScope),
      ),
    );
    expect(scope.canPop, isFalse);
    expect(
      tester.widget<BottomSheet>(find.byType(BottomSheet)).enableDrag,
      isFalse,
    );

    await settleDb(tester);
    await tester.pumpAndSettle();
    expect(find.byType(ContentProfileSheet), findsNothing);
  });

  group('guidelines', () {
    profileTestWidgets('feuille de création', (tester) async {
      final handle = tester.ensureSemantics();
      await openSheet(tester);

      await expectGuidelines(tester);
      handle.dispose();
    });

    profileTestWidgets('feuille de modification avec erreur', (tester) async {
      final handle = tester.ensureSemantics();
      await openSheet(
        tester,
        existing: (path) =>
            ContentProfile(songPath: path, kind: ContentKind.music),
      );
      await fixture.breakTable(tester);
      await tester.tap(find.text('Enregistrer'));
      await settleDb(tester);
      await tester.pumpAndSettle();
      expect(find.text('Enregistrement impossible'), findsOneWidget);

      await expectGuidelines(tester);
      handle.dispose();
    });

    profileTestWidgets('texte à 200 % : feuille sans débordement', (
      tester,
    ) async {
      await openSheet(
        tester,
        existing: (path) =>
            ContentProfile(songPath: path, kind: ContentKind.music),
        textScale: 2,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Supprimer le profil'), findsOneWidget);
    });
  });

  group('entrée du menu ⋮', () {
    Future<void> openMenu(
      WidgetTester tester, {
      required bool enabled,
      bool withCallback = true,
    }) async {
      learningEnabled.value = enabled;
      addTearDown(() => learningEnabled.value = false);
      await pumpApp(
        tester,
        Scaffold(
          body: SongRowTrailing(
            isFavorite: false,
            onToggleFavorite: () {},
            isCurrent: false,
            isPlaying: false,
            onAddToPlaylist: () {},
            onLearningProfile: withCallback ? () {} : null,
            songTitle: 'Alpha',
          ),
        ),
      );
      await tester.tap(find.byTooltip('Options de « Alpha »'));
      await tester.pumpAndSettle();
    }

    testWidgets('visible si le mode est actif', (tester) async {
      await openMenu(tester, enabled: true);

      expect(find.text("Profil d'apprentissage…"), findsOneWidget);
    });

    testWidgets('absente si le mode est désactivé', (tester) async {
      await openMenu(tester, enabled: false);

      expect(find.text("Profil d'apprentissage…"), findsNothing);
      expect(find.text('Ajouter aux favoris'), findsOneWidget);
    });

    testWidgets('absente sans rappel fourni', (tester) async {
      await openMenu(tester, enabled: true, withCallback: false);

      expect(find.text("Profil d'apprentissage…"), findsNothing);
    });

    testWidgets('suit le réglage entre deux ouvertures', (tester) async {
      await openMenu(tester, enabled: false);
      expect(find.text("Profil d'apprentissage…"), findsNothing);
      await tester.tapAt(const Offset(1, 1));
      await tester.pumpAndSettle();

      learningEnabled.value = true;
      await tester.tap(find.byTooltip('Options de « Alpha »'));
      await tester.pumpAndSettle();

      expect(find.text("Profil d'apprentissage…"), findsOneWidget);
    });

    testWidgets('un appui déclenche le rappel', (tester) async {
      var opened = 0;
      learningEnabled.value = true;
      addTearDown(() => learningEnabled.value = false);
      await pumpApp(
        tester,
        Scaffold(
          body: SongRowTrailing(
            isFavorite: false,
            onToggleFavorite: () {},
            isCurrent: false,
            isPlaying: false,
            onAddToPlaylist: () {},
            onLearningProfile: () => opened++,
            songTitle: 'Alpha',
          ),
        ),
      );
      await tester.tap(find.byTooltip('Options de « Alpha »'));
      await tester.pumpAndSettle();
      await tester.tap(find.text("Profil d'apprentissage…"));
      await tester.pumpAndSettle();

      expect(opened, 1);
    });
  });
}
