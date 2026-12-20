import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/daily_challenge.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/providers/solo_game.dart';
import 'package:quiz_arena/screens/solo/game_setup_screen.dart';
import 'package:quiz_arena/screens/solo/solo_game_screen.dart';
import 'package:quiz_arena/services/question_source.dart';

/// Remembers how it was asked, and always returns 3 questions.
class _RecordingSource implements QuestionSource {
  int? amount;
  String? category;
  String? difficulty;

  @override
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  }) async {
    this.amount = amount;
    this.category = category;
    this.difficulty = difficulty;
    return [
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
}

final _daily = DailyChallenge(day: DateTime(2026, 12, 20), category: 'Books');

Future<void> _pump(
  WidgetTester tester,
  _RecordingSource source, {
  VoidCallback? onDailyFinished,
}) {
  return tester.pumpWidget(
    Provider<QuestionSource>.value(
      value: source,
      child: MaterialApp(
        home: GameSetupScreen(daily: _daily, onDailyFinished: onDailyFinished),
      ),
    ),
  );
}

void main() {
  testWidgets('shows the category and only a start button', (tester) async {
    await _pump(tester, _RecordingSource());

    expect(find.text('Daily challenge'), findsOneWidget);
    expect(find.text('Books'), findsOneWidget);
    expect(find.byKey(const ValueKey('startDaily')), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.byType(SegmentedButton<String>), findsNothing);
  });

  testWidgets('asks for 10 questions of the daily category, any difficulty', (
    tester,
  ) async {
    final source = _RecordingSource();
    await _pump(tester, source);

    await tester.tap(find.byKey(const ValueKey('startDaily')));
    await tester.pump();

    expect(source.amount, DailyChallenge.questionCount);
    expect(source.category, 'Books');
    expect(source.difficulty, isNull);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(SoloGameScreen), findsOneWidget);

    // Leave the pending countdown timer behind.
    await tester.pump(SoloGame.countdownTime);
    await tester.pageBack();
  });

  testWidgets('reports once when the game is finished', (tester) async {
    int finished = 0;
    await _pump(tester, _RecordingSource(), onDailyFinished: () => finished++);

    await tester.tap(find.byKey(const ValueKey('startDaily')));
    await tester.pump();
    await tester.pump(SoloGame.countdownTime);

    for (int i = 0; i < 3; i++) {
      expect(finished, 0);
      await tester.tap(find.text('right$i'));
      await tester.pump();
      await tester.pump(SoloGame.feedbackTime);
    }

    expect(finished, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(finished, 1);
  });
}
