import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/question_pack.dart';
import 'package:quiz_arena/screens/packs/pack_question_screen.dart';

void main() {
  late PackQuestion? result;

  Future<void> openScreen(WidgetTester tester, {PackQuestion? question}) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    result = null;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await Navigator.of(context).push<PackQuestion>(
                    MaterialPageRoute(
                      builder: (context) =>
                          PackQuestionScreen(number: 1, question: question),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  Future<void> fillIn(WidgetTester tester, List<String> values) async {
    Finder fields = find.byType(TextFormField);
    for (int i = 0; i < values.length; i++) {
      await tester.enterText(fields.at(i), values[i]);
    }
  }

  testWidgets('returns the question with the chosen correct answer', (
    tester,
  ) async {
    await openScreen(tester);
    await fillIn(tester, ['Which language does Flutter use?', 'Kotlin', 'Swift', 'Dart', 'Java']);

    await tester.tap(find.byTooltip('Mark option C as correct'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.text, 'Which language does Flutter use?');
    expect(result!.correctAnswer, 'Dart');
    expect(result!.incorrectAnswers, ['Kotlin', 'Swift', 'Java']);
  });

  testWidgets('shows errors for empty fields and stays open', (tester) async {
    await openScreen(tester);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('Please enter the question.'), findsOneWidget);
    expect(find.text('Please fill in every option.'), findsNWidgets(4));
    expect(find.byType(PackQuestionScreen), findsOneWidget);
    expect(result, isNull);
  });

  testWidgets('does not accept two options that are the same', (tester) async {
    await openScreen(tester);
    await fillIn(tester, ['What is Dart?', 'A language', 'A bird', 'a language', 'A car']);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('The four options must all be different.'), findsOneWidget);
    expect(find.byType(PackQuestionScreen), findsOneWidget);
  });

  testWidgets('editing starts with the saved question', (tester) async {
    await openScreen(
      tester,
      question: const PackQuestion(
        text: 'Who makes Flutter?',
        correctAnswer: 'Google',
        incorrectAnswers: ['Apple', 'Meta', 'Microsoft'],
      ),
    );

    expect(find.text('Edit question'), findsOneWidget);
    expect(find.text('Who makes Flutter?'), findsOneWidget);
    expect(find.text('Google'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(result!.correctAnswer, 'Google');
    expect(result!.incorrectAnswers, ['Apple', 'Meta', 'Microsoft']);
  });
}
