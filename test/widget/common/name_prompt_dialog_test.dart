import 'package:audio_player/widget/common/name_prompt_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Future<String?> result;

  Future<void> open(WidgetTester tester, {String initial = ''}) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => result = showNamePrompt(
              context,
              title: 'Renommer',
              initial: initial,
            ),
            child: const Text('ouvrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
  }

  testWidgets('affiche le titre et la valeur initiale', (tester) async {
    await open(tester, initial: 'Rock');

    expect(find.text('Renommer'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Rock'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).autofocus, isTrue);
  });

  testWidgets('OK renvoie le texte saisi', (tester) async {
    await open(tester, initial: 'Rock');

    await tester.enterText(find.byType(TextField), 'Jazz');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(await result, 'Jazz');
    expect(find.byType(NamePromptDialog), findsNothing);
  });

  testWidgets('OK sans modification renvoie la valeur initiale', (
    tester,
  ) async {
    await open(tester, initial: 'Rock');

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(await result, 'Rock');
  });

  testWidgets('Annuler renvoie null', (tester) async {
    await open(tester, initial: 'Rock');

    await tester.enterText(find.byType(TextField), 'Jazz');
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();

    expect(await result, isNull);
  });

  testWidgets('le contrôleur est libéré avec le dialogue', (tester) async {
    await open(tester);
    final controller = tester
        .widget<TextField>(find.byType(TextField))
        .controller!;

    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();

    expect(() => controller.addListener(() {}), throwsFlutterError);
  });
}
