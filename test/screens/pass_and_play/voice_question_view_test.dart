import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/app_settings.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/providers/voice_provider.dart';
import 'package:quiz_arena/screens/pass_and_play/question_view.dart';

import '../../helpers/voice_fakes.dart';

void main() {
  testWidgets('the shared question view reads and takes a spoken answer', (
    tester,
  ) async {
    final tts = FakeTts();
    final speech = FakeSpeech()..heard = 'second';
    final question = Question(
      text: 'Which planet is red',
      category: 'Science',
      difficulty: 'easy',
      correctAnswer: 'Mars',
      incorrectAnswers: ['Venus', 'Jupiter', 'Saturn'],
    );
    final chosen = <String>[];
    final voice = VoiceProvider(
      tts: tts,
      speech: speech,
      settings: () => const AppSettings(readAloud: true),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<VoiceProvider>.value(
        value: voice,
        child: MaterialApp(
          home: Scaffold(
            body: QuestionView(
              playerName: 'Amy',
              question: question,
              questionNumber: 1,
              totalQuestions: 5,
              timeLimitSeconds: 20,
              secondsLeft: 20,
              score: 0,
              answered: false,
              selectedAnswer: null,
              onAnswer: chosen.add,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tts.spoken.single, contains('Which planet is red'));

    await tester.tap(find.byKey(const ValueKey('micButton')));
    await tester.pump();
    await tester.pump();

    expect(chosen, [question.answers[1]]);
  });

  testWidgets('without voice the view is the same as before', (tester) async {
    final question = Question(
      text: 'Which planet is red',
      category: 'Science',
      difficulty: 'easy',
      correctAnswer: 'Mars',
      incorrectAnswers: ['Venus', 'Jupiter', 'Saturn'],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QuestionView(
            playerName: 'Amy',
            question: question,
            questionNumber: 1,
            totalQuestions: 5,
            timeLimitSeconds: 20,
            secondsLeft: 20,
            score: 0,
            answered: false,
            selectedAnswer: null,
            onAnswer: (_) {},
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.volume_up), findsNothing);
    expect(find.text('Mars'), findsOneWidget);
  });
}
