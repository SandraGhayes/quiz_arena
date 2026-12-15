import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/player.dart';
import 'package:quiz_arena/providers/pass_and_play_game.dart';

import '../helpers/member3_fakes.dart';

PassAndPlayGame _game(
  FakeQuestionSource source, {
  List<String> names = const ['Ann', 'Ben'],
  int questions = 2,
}) {
  return PassAndPlayGame(
    playerNames: names,
    questionCount: questions,
    questionSource: source,
    category: 'Science',
    difficulty: 'easy',
  );
}

/// Answers the current question and waits for the feedback pause.
void _answer(FakeAsync async, PassAndPlayGame game, String? answer) {
  game.chooseAnswer(answer);
  async.elapse(PassAndPlayGame.feedbackTime);
}

void main() {
  group('loading questions', () {
    test('starts in loading, then hands the phone to the first player', () {
      fakeAsync((async) {
        FakeQuestionSource source = FakeQuestionSource();
        PassAndPlayGame game = _game(source, questions: 5);
        expect(game.phase, GamePhase.loading);

        game.loadQuestions();
        async.flushMicrotasks();

        expect(game.phase, GamePhase.handoff);
        expect(game.questions, hasLength(5));
        expect(game.currentPlayer.name, 'Ann');
        expect(source.lastAmount, 5);
        expect(source.lastCategory, 'Science');
        expect(source.lastDifficulty, 'easy');
      });
    });

    test('shows an error when loading fails', () {
      fakeAsync((async) {
        FakeQuestionSource source = FakeQuestionSource()..fail = true;
        PassAndPlayGame game = _game(source);

        game.loadQuestions();
        async.flushMicrotasks();

        expect(game.phase, GamePhase.error);
        expect(game.errorMessage, 'Could not load questions. Please try again.');
      });
    });

    test('shows an error when no questions match the settings', () {
      fakeAsync((async) {
        FakeQuestionSource source = FakeQuestionSource()..empty = true;
        PassAndPlayGame game = _game(source);

        game.loadQuestions();
        async.flushMicrotasks();

        expect(game.phase, GamePhase.error);
        expect(game.errorMessage, contains('No questions match'));
      });
    });
  });

  group('playing (game states: setup -> playing -> finished)', () {
    test('each player plays every question on their own turn', () {
      fakeAsync((async) {
        PassAndPlayGame game = _game(FakeQuestionSource());
        game.loadQuestions();
        async.flushMicrotasks();

        game.startTurn();
        expect(game.phase, GamePhase.playing);
        expect(game.currentQuestionIndex, 0);
        expect(game.secondsLeft, PassAndPlayGame.timeLimitSeconds);

        // Ann: both right.
        _answer(async, game, rightAnswer(1));
        expect(game.currentQuestionIndex, 1);
        expect(game.phase, GamePhase.playing);
        _answer(async, game, rightAnswer(2));

        // The phone is passed to Ben, starting again at question 1.
        expect(game.phase, GamePhase.handoff);
        expect(game.currentPlayer.name, 'Ben');
        expect(game.currentQuestionIndex, 0);
        expect(game.isLastPlayer, isTrue);

        // Ben: one right, one wrong.
        game.startTurn();
        _answer(async, game, rightAnswer(1));
        _answer(async, game, wrongAnswer(2));

        expect(game.phase, GamePhase.finished);

        Player ann = game.players[0];
        Player ben = game.players[1];
        expect(ann.correctCount, 2);
        expect(ann.bestStreak, 2);
        expect(ben.correctCount, 1);
        expect(ben.answers[1].isCorrect, isFalse);
        expect(ben.answers[1].points, 0);
        // A quick right answer gets 100 + up to 50 speed bonus; the second
        // right answer in a row adds a +10 streak bonus.
        expect(ann.answers[0].points, inInclusiveRange(100, 150));
        expect(ann.answers[1].points, greaterThan(ann.answers[0].points));
        expect(game.rankedPlayers.map((p) => p.name), ['Ann', 'Ben']);
        expect(game.winners.map((p) => p.name), ['Ann']);
      });
    });

    test('a second tap on the same question is ignored', () {
      fakeAsync((async) {
        PassAndPlayGame game = _game(FakeQuestionSource());
        game.loadQuestions();
        async.flushMicrotasks();
        game.startTurn();

        game.chooseAnswer(rightAnswer(1));
        game.chooseAnswer(wrongAnswer(1));

        expect(game.currentPlayer.answers, hasLength(1));
        expect(game.selectedAnswer, rightAnswer(1));
        expect(game.answered, isTrue);
      });
    });

    test('when the time runs out the answer is wrong and takes 20 s', () {
      fakeAsync((async) {
        PassAndPlayGame game = _game(FakeQuestionSource());
        game.loadQuestions();
        async.flushMicrotasks();
        game.startTurn();

        async.elapse(const Duration(seconds: PassAndPlayGame.timeLimitSeconds));

        PlayerAnswer answer = game.currentPlayer.answers.single;
        expect(answer.answer, isNull);
        expect(answer.isCorrect, isFalse);
        expect(answer.points, 0);
        expect(answer.timeMs, game.timeLimitMs);
        expect(game.selectedAnswer, isNull);
      });
    });

    test('a wrong answer resets the streak', () {
      fakeAsync((async) {
        PassAndPlayGame game = _game(FakeQuestionSource(), questions: 3);
        game.loadQuestions();
        async.flushMicrotasks();
        game.startTurn();

        _answer(async, game, rightAnswer(1));
        _answer(async, game, wrongAnswer(2));
        expect(game.currentPlayer.streak, 0);
        _answer(async, game, rightAnswer(3));

        expect(game.players[0].streak, 1);
        expect(game.players[0].bestStreak, 1);
      });
    });

    test('startTurn does nothing outside the handoff screen', () {
      fakeAsync((async) {
        PassAndPlayGame game = _game(FakeQuestionSource());
        game.startTurn();
        expect(game.phase, GamePhase.loading);
      });
    });

    test('answers are ignored before the turn starts', () {
      fakeAsync((async) {
        PassAndPlayGame game = _game(FakeQuestionSource());
        game.loadQuestions();
        async.flushMicrotasks();

        game.chooseAnswer(rightAnswer(1));
        expect(game.currentPlayer.answers, isEmpty);
      });
    });
  });

  group('results', () {
    test('same score and same time is a tie with two winners', () {
      fakeAsync((async) {
        PassAndPlayGame game = _game(FakeQuestionSource(), questions: 1);
        game.loadQuestions();
        async.flushMicrotasks();

        // Both players let the time run out: 0 points, 20 s each.
        for (int turn = 0; turn < 2; turn++) {
          game.startTurn();
          async.elapse(const Duration(seconds: PassAndPlayGame.timeLimitSeconds));
          async.elapse(PassAndPlayGame.feedbackTime);
        }

        expect(game.phase, GamePhase.finished);
        expect(game.winners, hasLength(2));
      });
    });

    test('with equal points the faster player ranks first', () {
      PassAndPlayGame game = _game(
        FakeQuestionSource(),
        names: ['Ann', 'Ben', 'Cat'],
      );
      game.players[0].addAnswer(
        PlayerAnswer(answer: 'a', isCorrect: true, points: 120, timeMs: 9000),
      );
      game.players[1].addAnswer(
        PlayerAnswer(answer: 'a', isCorrect: true, points: 120, timeMs: 4000),
      );
      game.players[2].addAnswer(
        PlayerAnswer(answer: 'a', isCorrect: true, points: 140, timeMs: 15000),
      );

      expect(game.rankedPlayers.map((p) => p.name), ['Cat', 'Ben', 'Ann']);
      expect(game.winners.map((p) => p.name), ['Cat']);
    });

    test('restart clears every score and loads new questions', () {
      fakeAsync((async) {
        FakeQuestionSource source = FakeQuestionSource();
        PassAndPlayGame game = _game(source, questions: 1);
        game.loadQuestions();
        async.flushMicrotasks();
        for (int turn = 0; turn < 2; turn++) {
          game.startTurn();
          _answer(async, game, rightAnswer(1));
        }
        expect(game.phase, GamePhase.finished);

        game.restart();
        async.flushMicrotasks();

        expect(source.calls, 2);
        expect(game.phase, GamePhase.handoff);
        expect(game.currentPlayerIndex, 0);
        expect(game.currentQuestionIndex, 0);
        for (Player player in game.players) {
          expect(player.score, 0);
          expect(player.answers, isEmpty);
          expect(player.bestStreak, 0);
        }
      });
    });
  });

  test('closing the screen during the feedback pause is safe', () {
    fakeAsync((async) {
      PassAndPlayGame game = _game(FakeQuestionSource());
      game.loadQuestions();
      async.flushMicrotasks();
      game.startTurn();

      game.chooseAnswer(rightAnswer(1));
      game.dispose();
      async.elapse(const Duration(seconds: 30));

      expect(game.currentQuestionIndex, 0);
    });
  });
}
