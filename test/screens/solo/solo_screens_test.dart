import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/models/solo_game_summary.dart';
import 'package:quiz_arena/models/trivia_category.dart';
import 'package:quiz_arena/providers/solo_game.dart';
import 'package:quiz_arena/screens/solo/game_setup_screen.dart';
import 'package:quiz_arena/screens/solo/solo_game_screen.dart';
import 'package:quiz_arena/screens/solo/solo_question_view.dart';
import 'package:quiz_arena/screens/solo/solo_results_view.dart';
import 'package:quiz_arena/services/api_question_source.dart';
import 'package:quiz_arena/services/question_source.dart';
import 'package:quiz_arena/services/solo_result_saver.dart';
import 'package:quiz_arena/services/trivia_api.dart';

List<Question> _questions() => [
  for (int i = 0; i < 3; i++)
    Question(
      text: 'Question $i',
      category: 'Art',
      difficulty: 'easy',
      correctAnswer: 'right$i',
      incorrectAnswers: ['wrong${i}a', 'wrong${i}b', 'wrong${i}c'],
    ),
];

class _FakeQuestionSource implements QuestionSource {
  @override
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  }) async => _questions();
}

/// Category loading that each test finishes by hand.
class _FakeCategories extends ApiQuestionSource {
  _FakeCategories() : super(TriviaApi(Dio()));

  final Completer<List<TriviaCategory>> next = Completer();

  @override
  Future<List<TriviaCategory>> getCategories() => next.future;
}

class _FakeSaver implements SoloResultSaver {
  final List<SoloGameSummary> saved = [];

  @override
  String newGameId() => 'game1';

  @override
  Future<void> save(SoloGameSummary summary) async => saved.add(summary);
}

Future<void> _pumpSetup(WidgetTester tester, _FakeCategories categories) {
  return tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiQuestionSource>.value(value: categories),
        Provider<QuestionSource>.value(value: _FakeQuestionSource()),
      ],
      child: const MaterialApp(home: GameSetupScreen()),
    ),
  );
}

/// A game that is past the countdown, on its first question.
Future<SoloGame> _startedGame(WidgetTester tester, {_FakeSaver? saver}) async {
  final game = SoloGame(
    questionSource: _FakeQuestionSource(),
    questionCount: 3,
    uid: saver == null ? null : 'user1',
    resultSaver: saver,
  );
  await game.start();
  await tester.pump(SoloGame.countdownTime);
  return game;
}

Future<void> _pumpView(WidgetTester tester, SoloGame game) {
  return tester.pumpWidget(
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
}

void _setScreen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Stops the game's timer and lets any pending pause run out.
Future<void> _end(WidgetTester tester, SoloGame game) async {
  await tester.pumpWidget(const SizedBox());
  game.dispose();
  await tester.pump(SoloGame.feedbackTime);
}

void main() {
  group('GameSetupScreen', () {
    testWidgets('shows a spinner, then the categories', (tester) async {
      final categories = _FakeCategories();
      await _pumpSetup(tester, categories);

      expect(find.text('Loading categories...'), findsOneWidget);

      categories.next.complete(const [
        TriviaCategory(id: 9, name: 'General Knowledge'),
      ]);
      await tester.pumpAndSettle();

      expect(find.text('Any category'), findsOneWidget);
      await tester.tap(find.text('Any category'));
      await tester.pumpAndSettle();
      expect(find.text('General Knowledge'), findsWidgets);
    });

    testWidgets('rejects 4 and 51 questions and accepts 10', (tester) async {
      _setScreen(tester, const Size(800, 1600));
      final categories = _FakeCategories();
      await _pumpSetup(tester, categories);
      categories.next.complete(const []);
      await tester.pumpAndSettle();

      final countField = find.byType(TextFormField);
      for (final value in ['4', '51']) {
        await tester.enterText(countField, value);
        await tester.tap(find.text('Start game'));
        await tester.pump();
        expect(find.text('Choose between 5 and 50 questions.'), findsOneWidget);
        expect(find.byType(SoloGameScreen), findsNothing);
      }

      await tester.enterText(countField, '10');
      await tester.tap(find.text('Start game'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Choose between 5 and 50 questions.'), findsNothing);
      expect(find.byType(SoloGameScreen), findsOneWidget);

      // Close the game route so its timer is stopped.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  });

  testWidgets('SoloGameScreen counts down, then shows the first question', (
    tester,
  ) async {
    _setScreen(tester, const Size(400, 900));
    final game = SoloGame(
      questionSource: _FakeQuestionSource(),
      questionCount: 3,
    );
    await game.start();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: game,
        child: const MaterialApp(home: SoloGameScreen()),
      ),
    );

    for (final text in ['3', '2', '1', 'Go!']) {
      expect(find.text(text), findsOneWidget);
      expect(find.byType(SoloQuestionView), findsNothing);
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.byType(SoloQuestionView), findsOneWidget);
    expect(find.text('Question 1 of 3'), findsOneWidget);
    await _end(tester, game);
  });

  group('SoloQuestionView', () {
    testWidgets('shows 4 answers and both lifelines; 50/50 leaves 2', (
      tester,
    ) async {
      _setScreen(tester, const Size(400, 900));
      final game = await _startedGame(tester);
      await _pumpView(tester, game);

      final answers = game.currentQuestion.answers;
      for (final answer in answers) {
        expect(find.text(answer), findsOneWidget);
      }
      expect(find.text('50/50'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);

      await tester.tap(find.text('50/50'));
      await tester.pump();

      final shown = answers.where((a) => find.text(a).evaluate().isNotEmpty);
      expect(shown, hasLength(2));
      expect(shown, contains(game.currentQuestion.correctAnswer));
      await _end(tester, game);
    });

    testWidgets('uses one column on a phone', (tester) async {
      _setScreen(tester, const Size(400, 900));
      final game = await _startedGame(tester);
      await _pumpView(tester, game);

      expect(find.byKey(const ValueKey('answerColumn')), findsOneWidget);
      expect(find.byKey(const ValueKey('answerGrid')), findsNothing);
      await _end(tester, game);
    });

    testWidgets('uses a 2x2 grid in landscape', (tester) async {
      _setScreen(tester, const Size(900, 500));
      final game = await _startedGame(tester);
      await _pumpView(tester, game);

      expect(find.byKey(const ValueKey('answerGrid')), findsOneWidget);
      expect(find.byKey(const ValueKey('answerColumn')), findsNothing);
      await _end(tester, game);
    });
  });

  group('SoloQuestionView after answering', () {
    Future<SoloGame> showGame(WidgetTester tester) async {
      _setScreen(tester, const Size(400, 900));
      final game = await _startedGame(tester);
      await _pumpView(tester, game);
      return game;
    }

    testWidgets('a correct answer shows the points', (tester) async {
      final game = await showGame(tester);
      await tester.tap(find.text('right0'));
      await tester.pump();

      final points = game.player.answers.single.points;
      expect(find.text('Correct! +$points points'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.byIcon(Icons.cancel), findsNothing);
      await _end(tester, game);
    });

    testWidgets('a wrong answer shows the correct one and is frozen', (
      tester,
    ) async {
      final game = await showGame(tester);
      await tester.tap(find.text('wrong0a'));
      await tester.pump();

      expect(find.text('Wrong, the answer was right0'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.byIcon(Icons.cancel), findsOneWidget);

      await tester.tap(find.text('right0'), warnIfMissed: false);
      await tester.pump();
      expect(game.selectedAnswer, 'wrong0a');
      expect(find.text('Wrong, the answer was right0'), findsOneWidget);
      await _end(tester, game);
    });

    testWidgets('skipping and running out of time have their own text', (
      tester,
    ) async {
      final game = await showGame(tester);
      await tester.tap(find.text('Skip'));
      await tester.pump();
      expect(find.text('Skipped'), findsOneWidget);

      await tester.pump(SoloGame.feedbackTime);
      await tester.pump(const Duration(seconds: SoloGame.timeLimitSeconds));
      expect(find.text("Time's up!"), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      await _end(tester, game);
    });
  });

  testWidgets('SoloResultsView lists every answer with the correct one', (
    tester,
  ) async {
    _setScreen(tester, const Size(800, 2400));
    final saver = _FakeSaver();
    final game = await _startedGame(tester, saver: saver);

    game.chooseAnswer('right0');
    await tester.pump(SoloGame.feedbackTime);
    game.useSkip();
    await tester.pump(SoloGame.feedbackTime);
    game.chooseAnswer('wrong2a');
    await tester.pump(SoloGame.feedbackTime);
    expect(game.phase, SoloPhase.finished);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SoloResultsView(game: game, onPlayAgain: () {}, onHome: () {}),
        ),
      ),
    );

    for (int i = 0; i < 3; i++) {
      expect(find.text('Question $i'), findsOneWidget);
      expect(find.textContaining('Correct answer: right$i'), findsOneWidget);
    }
    expect(find.textContaining('Your answer: right0'), findsOneWidget);
    expect(find.textContaining('Your answer: Skipped'), findsOneWidget);
    expect(find.textContaining('Your answer: wrong2a'), findsOneWidget);
    expect(find.text('Saved to your history and the leaderboards.'), findsOne);
    expect(saver.saved, hasLength(1));
    await _end(tester, game);
  });
}
