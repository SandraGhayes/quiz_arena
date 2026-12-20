import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/providers/solo_game.dart';
import 'package:quiz_arena/screens/solo/solo_question_view.dart';
import 'package:quiz_arena/services/question_source.dart';

class _Source implements QuestionSource {
  @override
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  }) async => [
    for (int i = 0; i < 3; i++)
      Question(
        text: 'Question $i',
        category: 'Art',
        difficulty: 'easy',
        correctAnswer: 'right$i',
        incorrectAnswers: ['wrong${i}a', 'wrong${i}b', 'wrong${i}c'],
      ),
  ];
}

void _resize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
}

void main() {
  testWidgets('rotating in the middle of a question keeps the question, '
      'the answers and the timer', (tester) async {
    addTearDown(tester.view.reset);
    _resize(tester, const Size(400, 800));
    final game = SoloGame(questionSource: _Source(), questionCount: 3);
    await game.start();
    await tester.pump(SoloGame.countdownTime);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: game,
        child: MaterialApp(
          home: Scaffold(
            body: Consumer<SoloGame>(
              builder: (context, game, child) => SoloQuestionView(game: game),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 5));
    final secondsBefore = game.secondsLeft;
    final shown = game.currentQuestion.text;
    expect(find.text(shown), findsOneWidget);

    _resize(tester, const Size(800, 400));
    await tester.pump();

    expect(find.text(shown), findsOneWidget);
    expect(game.currentQuestion.text, shown);
    expect(game.currentQuestionIndex, 0);
    expect(game.secondsLeft, secondsBefore);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    game.dispose();
    await tester.pump(SoloGame.feedbackTime);
  });
}
