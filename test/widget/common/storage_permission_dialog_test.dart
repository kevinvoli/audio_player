import 'package:audio_player/utils/permission.dart';
import 'package:audio_player/widget/common/storage_permission_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const settingsChannel = MethodChannel(
    'flutter.baseflow.com/permissions/methods',
  );
  const settingsButton = 'Ouvrir les réglages';

  late List<String> channelCalls;
  late Future<void> closed;

  setUp(() {
    channelCalls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(settingsChannel, (call) async {
          channelCalls.add(call.method);
          return true;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(settingsChannel, null);
  });

  Future<void> open(
    WidgetTester tester,
    StoragePermissionOutcome outcome,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                closed = showStoragePermissionDialog(context, outcome),
            child: const Text('ouvrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
  }

  testWidgets('refus simple : explication, Fermer, pas de bouton réglages', (
    tester,
  ) async {
    await open(tester, StoragePermissionOutcome.denied);

    expect(find.text('Accès aux fichiers audio'), findsOneWidget);
    expect(
      find.textContaining('nécessaire pour charger et lire'),
      findsOneWidget,
    );
    expect(find.text('Fermer'), findsOneWidget);
    expect(find.text(settingsButton), findsNothing);
  });

  testWidgets('refus définitif : explication des réglages et bouton', (
    tester,
  ) async {
    await open(tester, StoragePermissionOutcome.permanentlyDenied);

    expect(find.textContaining('refusé définitivement'), findsOneWidget);
    expect(find.text('Fermer'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, settingsButton), findsOneWidget);
  });

  testWidgets('accordée : traitée comme un refus simple (pas de réglages)', (
    tester,
  ) async {
    await open(tester, StoragePermissionOutcome.granted);

    expect(find.text(settingsButton), findsNothing);
    expect(find.textContaining('refusé définitivement'), findsNothing);
  });

  testWidgets('Fermer : ferme le dialogue sans ouvrir les réglages', (
    tester,
  ) async {
    await open(tester, StoragePermissionOutcome.permanentlyDenied);

    await tester.tap(find.text('Fermer'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    await expectLater(closed, completes);
    expect(channelCalls, isEmpty);
  });

  testWidgets('Ouvrir les réglages : ferme le dialogue et ouvre les réglages', (
    tester,
  ) async {
    await open(tester, StoragePermissionOutcome.permanentlyDenied);

    await tester.tap(find.text(settingsButton));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    await expectLater(closed, completes);
    expect(channelCalls, ['openAppSettings']);
  });

  testWidgets('un clic hors du dialogue le ferme sans ouvrir les réglages', (
    tester,
  ) async {
    await open(tester, StoragePermissionOutcome.denied);

    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(channelCalls, isEmpty);
  });

  testWidgets(
    'rejouable : rouvrir après fermeture affiche à nouveau le dialogue',
    (tester) async {
      await open(tester, StoragePermissionOutcome.denied);
      await tester.tap(find.text('Fermer'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
    },
  );
}
