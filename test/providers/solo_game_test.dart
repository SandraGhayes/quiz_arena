import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/models/solo_game_summary.dart';
import 'package:quiz_arena/providers/solo_game.dart';
import 'package:quiz_arena/services/api/api_exceptions.dart';
import 'package:quiz_arena/services/question_source.dart';
import 'package:quiz_arena/services/score_calculator.dart';
import 'package:quiz_arena/services/solo_result_saver.dart';

import '../helpers/fake_sound_service.dart';

// testWidgets is used for its fake clock: tester.pump(duration) moves the
// question timer and the feedback pause forward without real waiting.

List<Question> _questions(int count) => [
  for (int i = 0; i < count; i++)
    Question(
      text: 'Question $i',
      category: 'Art',
      difficulty: 'easy',
      correctAnswer: 'right',
      incorrectAnswers: const ['wrong1', 'wrong2', 'wrong3'],
    ),
];

class _FakeQuestionSource implements QuestionSource {
  _FakeQuestionSource({this.error});

  final Object? error;
  int calls = 0;
  String? lastCategory;
  String? lastDifficulty;

  @override
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  }) async {
    calls++;
    lastCategory = category;
    lastDifficulty = difficulty;
    if (error != null) throw error!;
    return _questions(3);
  }
}

class _FakeSaver implements SoloResultSaver {
  _FakeSaver({this.fail = false});

  final bool fail;
  final List<SoloGameSummary> saved = [];
  int ids = 0;

  @override
  String newGameId() => 'game${++ids}';

  @override
  Future<void> save(SoloGameSummary summary) async {
    if (fail) throw Exception('offline');
    saved.add(summary);
  }
}

SoloGame _game({
  _FakeQuestionSource? source,
  _FakeSaver? saver,
  FakeSoundService? sounds,
  String? uid = 'user1',
  int seed = 1,
}) {
  return SoloGame(
    questionSource: source ?? _FakeQuestionSource(),
    questionCount: 3,
    category: 'Art',
    difficulty: 'easy',
    uid: uid,
    resultSaver: saver,
    sounds: sounds,
    random: Random(seed),
  );
}

/// Loads the questions and waits for the countdown to finish.
Future<void> _start(WidgetTester tester, SoloGame game) async {
  await game.start();
  await tester.pump(SoloGame.countdownTime);
}

/// Answers and waits for the feedback pause, so the next question starts.
Future<void> _answer(WidgetTester tester, SoloGame game, String? answer) async {
  game.chooseAnswer(answer);
  await tester.pump(SoloGame.feedbackTime);
}

/// Stops the timer and lets any pending feedback pause run out.
Future<void> _end(WidgetTester tester, SoloGame game) async {
  game.dispose();
  await tester.pump(SoloGame.feedbackTime);
}

void main() {
  group('phases', () {
    testWidgets('setup -> loading -> countdown -> playing -> finished', (
      tester,
    ) async {
      final source = _FakeQuestionSource();
      final game = _game(source: source);
      final phases = <SoloPhase>[];
      game.addListener(() => phases.add(game.phase));

      expect(game.phase, SoloPhase.setup);
      await _start(tester, game);

      expect(phases.first, SoloPhase.loading);
      expect(phases, contains(SoloPhase.countdown));
      expect(game.phase, SoloPhase.playing);
      expect(source.lastCategory, 'Art');
      expect(source.lastDifficulty, 'easy');

      for (int i = 0; i < 3; i++) {
        expect(game.currentQuestionIndex, i);
        await _answer(tester, game, 'right');
      }
      expect(game.phase, SoloPhase.finished);
      await _end(tester, game);
    });

    testWidgets('an ApiException message is shown', (tester) async {
      final game = _game(
        source: _FakeQuestionSource(error: const NotEnoughQuestionsException()),
      );
      await _start(tester, game);

      expect(game.phase, SoloPhase.error);
      expect(game.errorMessage, const NotEnoughQuestionsException().message);
      await _end(tester, game);
    });

    testWidgets('other errors get a general message', (tester) async {
      final game = _game(source: _FakeQuestionSource(error: Exception('x')));
      await _start(tester, game);

      expect(game.phase, SoloPhase.error);
      expect(game.errorMessage, 'Could not load questions. Please try again.');
      await _end(tester, game);
    });
  });

  group('countdown', () {
    testWidgets('counts 3, 2, 1, Go! before the first question', (
      tester,
    ) async {
      final game = _game();
      await game.start();

      for (final number in [3, 2, 1, 0]) {
        expect(game.phase, SoloPhase.countdown);
        expect(game.countdown, number);
        // The question timer waits for the countdown.
        expect(game.secondsLeft, SoloGame.timeLimitSeconds);
        await tester.pump(const Duration(seconds: 1));
      }

      expect(game.phase, SoloPhase.playing);
      expect(game.secondsLeft, SoloGame.timeLimitSeconds);
      await tester.pump(const Duration(seconds: 1));
      expect(game.secondsLeft, SoloGame.timeLimitSeconds - 1);
      await _end(tester, game);
    });

    testWidgets('ticks on every number and plays the go sound', (tester) async {
      final sounds = FakeSoundService();
      final game = _game(sounds: sounds);
      await game.start();
      expect(sounds.played, ['tick']);

      await tester.pump(const Duration(seconds: 2));
      expect(sounds.played, ['tick', 'tick', 'tick']);

      await tester.pump(const Duration(seconds: 2));
      expect(game.phase, SoloPhase.playing);
      expect(sounds.played, ['tick', 'tick', 'tick', 'go']);
      await _end(tester, game);
    });

    testWidgets('makes no sound after the game is closed', (tester) async {
      final sounds = FakeSoundService();
      final game = _game(sounds: sounds);
      await game.start();
      game.dispose();

      await tester.pump(SoloGame.countdownTime);
      expect(sounds.played, ['tick']);
    });

    testWidgets('answers and lifelines do nothing yet', (tester) async {
      final game = _game();
      await game.start();

      game.chooseAnswer('right');
      game.useFiftyFifty();
      game.useSkip();

      expect(game.player.answers, isEmpty);
      expect(game.fiftyFiftyUsed, isFalse);
      expect(game.skipUsed, isFalse);
      await _end(tester, game);
    });

    testWidgets('starts again from 3 after a restart', (tester) async {
      final game = _game();
      await game.start();
      await tester.pump(const Duration(seconds: 2));
      expect(game.countdown, 1);

      await game.restart();
      expect(game.countdown, 3);
      await tester.pump(const Duration(seconds: 1));
      expect(game.countdown, 2);
      await _end(tester, game);
    });

    testWidgets('stops when the game is closed', (tester) async {
      final game = _game();
      await game.start();
      game.dispose();

      await tester.pump(SoloGame.countdownTime);
      expect(game.phase, SoloPhase.countdown);
    });
  });

  testWidgets('an answer stays on screen for the whole feedback pause', (
    tester,
  ) async {
    final game = _game();
    await _start(tester, game);

    game.chooseAnswer('wrong1');
    await tester.pump(
      SoloGame.feedbackTime - const Duration(milliseconds: 100),
    );
    expect(game.currentQuestionIndex, 0);
    expect(game.answered, isTrue);
    expect(game.selectedAnswer, 'wrong1');

    // A second tap during the pause changes nothing.
    game.chooseAnswer('right');
    expect(game.selectedAnswer, 'wrong1');
    expect(game.player.answers, hasLength(1));

    await tester.pump(const Duration(milliseconds: 100));
    expect(game.currentQuestionIndex, 1);
    expect(game.answered, isFalse);
    await _end(tester, game);
  });

  group('scoring', () {
    testWidgets('correct, wrong and time up', (tester) async {
      final game = _game();
      final calculator = ScoreCalculator();
      await _start(tester, game);

      await _answer(tester, game, 'right');
      await _answer(tester, game, 'wrong1');
      await tester.pump(const Duration(seconds: SoloGame.timeLimitSeconds));
      await tester.pump(SoloGame.feedbackTime);

      final answers = game.player.answers;
      expect(answers[0].isCorrect, isTrue);
      expect(
        answers[0].points,
        calculator.calculatePoints(
          isCorrect: true,
          timeUsedMs: answers[0].timeMs,
          timeLimitMs: game.timeLimitMs,
          streak: 1,
        ),
      );
      // Answered right away, so close to the full speed bonus.
      expect(answers[0].points, greaterThanOrEqualTo(145));
      expect(answers[1].points, 0);
      expect(answers[2].answer, isNull);
      expect(answers[2].timeMs, game.timeLimitMs);
      expect(answers[2].points, 0);
      expect(game.player.streak, 0);
      expect(game.phase, SoloPhase.finished);
      await _end(tester, game);
    });

    testWidgets('a streak adds the streak bonus', (tester) async {
      final game = _game();
      await _start(tester, game);

      await _answer(tester, game, 'right');
      await _answer(tester, game, 'right');

      final second = game.player.answers[1];
      expect(
        second.points,
        ScoreCalculator().calculatePoints(
          isCorrect: true,
          timeUsedMs: second.timeMs,
          timeLimitMs: game.timeLimitMs,
          streak: 2,
        ),
      );
      expect(second.points, greaterThan(game.player.answers[0].points));
      expect(game.player.bestStreak, 2);
      await _end(tester, game);
    });
  });

  group('answer sounds', () {
    /// A game on its first question, with the countdown sounds cleared.
    Future<SoloGame> startGame(
      WidgetTester tester,
      FakeSoundService sounds,
    ) async {
      final game = _game(sounds: sounds);
      await _start(tester, game);
      sounds.played.clear();
      return game;
    }

    testWidgets('a right answer plays the correct sound once', (tester) async {
      final sounds = FakeSoundService();
      final game = await startGame(tester, sounds);

      game.chooseAnswer('right');
      game.chooseAnswer('right');
      expect(sounds.played, ['correct']);
      await _end(tester, game);
    });

    testWidgets('a wrong answer plays the wrong sound', (tester) async {
      final sounds = FakeSoundService();
      final game = await startGame(tester, sounds);

      game.chooseAnswer('wrong1');
      expect(sounds.played, ['wrong']);
      await _end(tester, game);
    });

    testWidgets('running out of time plays the wrong sound', (tester) async {
      final sounds = FakeSoundService();
      final game = await startGame(tester, sounds);

      await tester.pump(const Duration(seconds: SoloGame.timeLimitSeconds));
      expect(sounds.played, ['wrong']);
      await _end(tester, game);
    });

    testWidgets('a skip is silent', (tester) async {
      final sounds = FakeSoundService();
      final game = await startGame(tester, sounds);

      game.useSkip();
      await tester.pump(SoloGame.feedbackTime);
      expect(game.currentQuestionIndex, 1);
      expect(sounds.played, isEmpty);
      await _end(tester, game);
    });
  });

  group('50/50', () {
    testWidgets('hides exactly two wrong answers, never the right one', (
      tester,
    ) async {
      for (int seed = 0; seed < 200; seed++) {
        final game = _game(seed: seed);
        await _start(tester, game);
        game.useFiftyFifty();

        expect(game.hiddenAnswers, hasLength(2));
        expect(game.hiddenAnswers, isNot(contains('right')));
        expect(
          game.currentQuestion.incorrectAnswers,
          containsAll(game.hiddenAnswers),
        );
        await _end(tester, game);
      }
    });

    testWidgets('works once per game and clears on the next question', (
      tester,
    ) async {
      final game = _game();
      await _start(tester, game);

      expect(game.canUseFiftyFifty, isTrue);
      game.useFiftyFifty();
      expect(game.fiftyFiftyUsed, isTrue);
      expect(game.canUseFiftyFifty, isFalse);

      await _answer(tester, game, 'right');
      expect(game.hiddenAnswers, isEmpty);
      game.useFiftyFifty();
      expect(game.hiddenAnswers, isEmpty);
      await _end(tester, game);
    });

    testWidgets('does nothing after answering', (tester) async {
      final game = _game();
      await _start(tester, game);

      game.chooseAnswer('right');
      game.useFiftyFifty();

      expect(game.fiftyFiftyUsed, isFalse);
      expect(game.hiddenAnswers, isEmpty);
      await _end(tester, game);
    });
  });

  group('skip', () {
    testWidgets('gives 0 points, keeps the streak and is marked skipped', (
      tester,
    ) async {
      final game = _game();
      await _start(tester, game);

      await _answer(tester, game, 'right');
      game.useSkip();
      await tester.pump(SoloGame.feedbackTime);

      final skipped = game.player.answers[1];
      expect(skipped.skipped, isTrue);
      expect(skipped.points, 0);
      expect(game.player.streak, 1);
      expect(game.currentQuestionIndex, 2);

      await _answer(tester, game, 'right');
      expect(game.player.streak, 2);
      expect(game.player.answers.where((a) => a.skipped), hasLength(1));
      await _end(tester, game);
    });

    testWidgets('can only be used once', (tester) async {
      final game = _game();
      await _start(tester, game);

      game.useSkip();
      await tester.pump(SoloGame.feedbackTime);
      expect(game.canUseSkip, isFalse);
      game.useSkip();

      expect(game.player.answers, hasLength(1));
      expect(game.currentQuestionIndex, 1);
      await _end(tester, game);
    });
  });

  group('saving', () {
    Future<SoloGame> playToEnd(WidgetTester tester, SoloGame game) async {
      await _start(tester, game);
      await _answer(tester, game, 'right');
      await _answer(tester, game, 'right');
      await _answer(tester, game, 'wrong1');
      await tester.pump();
      return game;
    }

    testWidgets('saves once with the right summary', (tester) async {
      final saver = _FakeSaver();
      final game = await playToEnd(tester, _game(saver: saver));

      expect(game.saveState, SaveState.saved);
      await game.saveResult();
      expect(saver.saved, hasLength(1));

      final summary = saver.saved.single;
      expect(summary.gameId, 'game1');
      expect(summary.uid, 'user1');
      expect(summary.category, 'Art');
      expect(summary.difficulty, 'easy');
      expect(summary.points, game.player.score);
      expect(summary.correct, 2);
      expect(summary.totalQuestions, 3);
      expect(summary.timeMs, game.player.totalTimeMs);
      expect(summary.bestStreak, 2);
      expect(summary.questions, game.questions);
      expect(summary.answers.map((a) => a.answer), [
        'right',
        'right',
        'wrong1',
      ]);
      expect(summary.answers.map((a) => a.isCorrect), [true, true, false]);
      await _end(tester, game);
    });

    testWidgets('guests are not saved', (tester) async {
      final saver = _FakeSaver();
      final game = await playToEnd(tester, _game(saver: saver, uid: null));

      expect(game.phase, SoloPhase.finished);
      expect(game.saveState, SaveState.idle);
      expect(saver.saved, isEmpty);
      await _end(tester, game);
    });

    testWidgets('a failed save does not stop the game', (tester) async {
      final game = await playToEnd(
        tester,
        _game(saver: _FakeSaver(fail: true)),
      );

      expect(game.phase, SoloPhase.finished);
      expect(game.saveState, SaveState.failed);
      await _end(tester, game);
    });
  });

  testWidgets('restart resets the game with the same settings', (tester) async {
    final source = _FakeQuestionSource();
    final saver = _FakeSaver();
    final game = _game(source: source, saver: saver);
    await _start(tester, game);

    game.useFiftyFifty();
    game.useSkip();
    await game.restart();
    expect(game.phase, SoloPhase.countdown);
    // The old feedback pause must not move the new game on.
    await tester.pump(SoloGame.countdownTime);

    expect(source.calls, 2);
    expect(source.lastCategory, 'Art');
    expect(game.phase, SoloPhase.playing);
    expect(game.currentQuestionIndex, 0);
    expect(game.player.answers, isEmpty);
    expect(game.player.score, 0);
    expect(game.fiftyFiftyUsed, isFalse);
    expect(game.skipUsed, isFalse);
    expect(game.hiddenAnswers, isEmpty);
    expect(game.saveState, SaveState.idle);
    await _end(tester, game);
  });
}
