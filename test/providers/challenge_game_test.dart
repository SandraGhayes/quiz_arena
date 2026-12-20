import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/challenge.dart';
import 'package:quiz_arena/models/challenge_attempt.dart';
import 'package:quiz_arena/providers/challenge_game.dart';
import 'package:quiz_arena/services/challenge_service.dart';

import '../helpers/member3_fakes.dart';

void main() {
  late FakeChallengeService service;
  late MemoryAttemptStore store;
  late int finishedCalls;
  late int closedCalls;

  setUp(() {
    service = FakeChallengeService();
    store = MemoryAttemptStore();
    finishedCalls = 0;
    closedCalls = 0;
  });

  ChallengeGame newGame({bool withStore = true, int questions = 3}) {
    return ChallengeGame(
      challenge: makeChallenge(
        status: Challenge.accepted,
        questionCount: questions,
      ),
      uid: 'bob',
      nickname: 'Bob',
      challengeService: service,
      attemptStore: withStore ? store : null,
      onFinished: () => finishedCalls++,
      onClosed: () => closedCalls++,
    );
  }

  /// Answers question [number] and waits for the next one.
  void answer(FakeAsync async, ChallengeGame game, String? text) {
    game.chooseAnswer(text);
    async.elapse(ChallengeGame.feedbackTime);
  }

  test('start() saves the attempt on the phone and marks it started', () {
    fakeAsync((async) {
      ChallengeGame game = newGame();
      expect(game.phase, ChallengePhase.ready);

      game.start();
      async.flushMicrotasks();

      expect(game.phase, ChallengePhase.playing);
      expect(service.started, ['c1']);
      expect(store.waiting.keys, ['c1_bob']);
      // Not answered yet, so every question counts as timed out.
      ChallengeAttempt saved = store.waiting['c1_bob']!.attempt;
      expect(saved.points, 0);
      expect(saved.timeMs, 3 * game.timeLimitMs);

      game.start();
      async.flushMicrotasks();
      expect(service.started, hasLength(1));
      game.dispose();
    });
  });

  test('every answer is saved on the phone straight away', () {
    fakeAsync((async) {
      ChallengeGame game = newGame();
      game.start();
      async.flushMicrotasks();

      game.chooseAnswer(rightAnswer(1));
      async.flushMicrotasks();

      SavedAttempt saved = store.waiting['c1_bob']!;
      expect(saved.answers, hasLength(1));
      expect(saved.attempt.correct, 1);
      expect(saved.attempt.points, game.player.score);
      expect(store.saveCount, 2);
      game.dispose();
    });
  });

  test('finishing the game uploads the score and clears the local copy', () {
    fakeAsync((async) {
      ChallengeGame game = newGame();
      game.start();
      answer(async, game, rightAnswer(1));
      answer(async, game, wrongAnswer(2));
      answer(async, game, rightAnswer(3));
      async.flushMicrotasks();

      expect(game.phase, ChallengePhase.submitted);
      SubmittedScore sent = service.submitted.single;
      expect(sent.challengeId, 'c1');
      expect(sent.uid, 'bob');
      expect(sent.correct, 2);
      expect(sent.points, game.player.score);
      expect(sent.timeMs, game.player.totalTimeMs);
      expect(sent.bestStreak, 1);
      expect(store.waiting, isEmpty);
      expect(finishedCalls, 1);
      game.dispose();
    });
  });

  test('no internet: the game ends saved on the phone', () {
    fakeAsync((async) {
      service.submitError = Exception('network down');
      ChallengeGame game = newGame(questions: 1);
      game.start();
      answer(async, game, rightAnswer(1));
      async.flushMicrotasks();

      expect(game.phase, ChallengePhase.savedOffline);
      expect(service.submitted, isEmpty);
      expect(store.waiting['c1_bob']!.attempt.correct, 1);
      expect(finishedCalls, 1);

      // "Try again now" once the connection is back.
      service.submitError = null;
      game.retryUpload();
      async.flushMicrotasks();

      expect(game.phase, ChallengePhase.submitted);
      expect(service.submitted.single.correct, 1);
      expect(store.waiting, isEmpty);
      game.dispose();
    });
  });

  test('an upload that hangs times out and is kept on the phone', () {
    fakeAsync((async) {
      service.submitGate = Completer<void>();
      ChallengeGame game = newGame(questions: 1);
      game.start();
      answer(async, game, rightAnswer(1));
      async.flushMicrotasks();
      expect(game.phase, ChallengePhase.submitting);

      async.elapse(ChallengeGame.uploadTimeout);

      expect(game.phase, ChallengePhase.savedOffline);
      expect(store.waiting, hasLength(1));
      game.dispose();
    });
  });

  test('Firestore refusing the score shows the error and drops the copy', () {
    fakeAsync((async) {
      service.submitError = ChallengeException('This challenge was declined.');
      ChallengeGame game = newGame(questions: 1);
      game.start();
      answer(async, game, rightAnswer(1));
      async.flushMicrotasks();

      expect(game.phase, ChallengePhase.error);
      expect(game.errorMessage, 'This challenge was declined.');
      expect(store.waiting, isEmpty);
      game.dispose();
    });
  });

  test('without a local store a network error is shown as an error', () {
    fakeAsync((async) {
      service.submitError = Exception('network down');
      ChallengeGame game = newGame(withStore: false, questions: 1);
      game.start();
      answer(async, game, rightAnswer(1));
      async.flushMicrotasks();

      expect(game.phase, ChallengePhase.error);
      expect(game.errorMessage, contains('Check your connection'));
      game.dispose();
    });
  });

  test('quitting in the middle sends the score so far', () {
    fakeAsync((async) {
      ChallengeGame game = newGame();
      game.start();
      answer(async, game, rightAnswer(1));
      int firstAnswerMs = game.player.totalTimeMs;

      game.forfeit();
      async.flushMicrotasks();

      expect(game.phase, ChallengePhase.submitted);
      expect(game.player.answers, hasLength(3));
      expect(game.player.answers[1].answer, isNull);
      expect(game.player.answers[2].points, 0);
      SubmittedScore sent = service.submitted.single;
      expect(sent.correct, 1);
      expect(sent.timeMs, firstAnswerMs + 2 * game.timeLimitMs);
      game.dispose();
    });
  });

  test('a question that times out counts as wrong and moves on', () {
    fakeAsync((async) {
      ChallengeGame game = newGame();
      game.start();

      async.elapse(const Duration(seconds: ChallengeGame.timeLimitSeconds));
      expect(game.answered, isTrue);
      expect(game.player.answers.single.answer, isNull);
      expect(game.player.answers.single.timeMs, game.timeLimitMs);

      async.elapse(ChallengeGame.feedbackTime);
      expect(game.currentQuestionIndex, 1);
      expect(game.secondsLeft, ChallengeGame.timeLimitSeconds);
      game.dispose();
    });
  });

  test('a second tap and taps before Start are ignored', () {
    fakeAsync((async) {
      ChallengeGame game = newGame();
      game.chooseAnswer(rightAnswer(1));
      expect(game.player.answers, isEmpty);

      game.start();
      game.chooseAnswer(wrongAnswer(1));
      game.chooseAnswer(rightAnswer(1));
      expect(game.player.answers.single.isCorrect, isFalse);
      game.dispose();
    });
  });

  test('closing the screen tells the provider', () {
    fakeAsync((async) {
      ChallengeGame game = newGame();
      game.start();
      game.dispose();
      async.elapse(const Duration(minutes: 1));

      expect(closedCalls, 1);
      expect(service.submitted, isEmpty);
    });
  });
}
