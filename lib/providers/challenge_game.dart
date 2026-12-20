import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/challenge.dart';
import '../models/challenge_attempt.dart';
import '../models/player.dart';
import '../models/question.dart';
import '../services/challenge_attempt_store.dart';
import '../services/challenge_service.dart';
import '../services/question_timer.dart';
import '../services/score_calculator.dart';

/// ready -> playing -> submitting -> submitted.
/// If the upload fails because there is no internet, the game ends in
/// savedOffline instead: the score is on the phone and is sent later.
/// error is only used when Firestore refuses the score (for example the
/// challenge was declined).
enum ChallengePhase {
  ready,
  playing,
  submitting,
  submitted,
  savedOffline,
  error,
}

/// The view-model for one player's turn in a friend challenge.
class ChallengeGame extends ChangeNotifier {
  static const int timeLimitSeconds = 20;
  static const Duration feedbackTime = Duration(milliseconds: 900);
  static const Duration uploadTimeout = Duration(seconds: 10);

  final Challenge challenge;
  final String uid;
  final ChallengeService challengeService;
  final ChallengeAttemptStore? attemptStore;
  final ScoreCalculator scoreCalculator;
  final Player player;
  final QuestionTimer timer = QuestionTimer(timeLimitSeconds);

  /// Called when the upload has finished, worked or not.
  final VoidCallback? onFinished;

  /// Called when the game screen is closed.
  final VoidCallback? onClosed;

  ChallengePhase phase = ChallengePhase.ready;
  int currentQuestionIndex = 0;
  bool answered = false;
  String? selectedAnswer;
  String? errorMessage;
  DateTime _startedAt = DateTime.now();
  Future<void> _lastSave = Future.value();
  bool _disposed = false;

  ChallengeGame({
    required this.challenge,
    required this.uid,
    required String nickname,
    required this.challengeService,
    this.attemptStore,
    this.onFinished,
    this.onClosed,
    ScoreCalculator? scoreCalculator,
  })  : player = Player(nickname),
        scoreCalculator = scoreCalculator ?? ScoreCalculator();

  List<Question> get questions => challenge.questions;

  Question get currentQuestion => questions[currentQuestionIndex];

  int get timeLimitMs => timeLimitSeconds * 1000;

  int get secondsLeft => timer.secondsLeft;

  /// Starts the game and saves the attempt on the phone straight away.
  /// From now on this challenge counts as played, even if the app closes.
  void start() {
    if (phase != ChallengePhase.ready) {
      return;
    }
    phase = ChallengePhase.playing;
    _startedAt = DateTime.now();
    _startQuestion();
    _update();
    _queueSave();
    challengeService.markStarted(challenge.id, uid).catchError((Object e) {
      debugPrint('Could not mark the challenge as started: $e');
    });
  }

  void _startQuestion() {
    answered = false;
    selectedAnswer = null;
    timer.start(onTick: _update, onTimeUp: () => chooseAnswer(null));
  }

  /// [answer] is null when the time ran out.
  void chooseAnswer(String? answer) {
    if (phase != ChallengePhase.playing || answered) {
      return;
    }
    int usedMs = timer.stop();
    if (answer == null) {
      usedMs = timeLimitMs;
    }
    answered = true;
    selectedAnswer = answer;
    _recordAnswer(answer, usedMs);
    _update();
    _queueSave();
    Future.delayed(feedbackTime, _goToNextQuestion);
  }

  void _goToNextQuestion() {
    if (_disposed || phase != ChallengePhase.playing) {
      return;
    }
    if (currentQuestionIndex < questions.length - 1) {
      currentQuestionIndex++;
      _startQuestion();
      _update();
    } else {
      submit();
    }
  }

  void _recordAnswer(String? answer, int timeUsedMs) {
    bool isCorrect = currentQuestion.isCorrect(answer);
    int usedMs = timeUsedMs.clamp(0, timeLimitMs);

    if (isCorrect) {
      player.streak++;
      if (player.streak > player.bestStreak) {
        player.bestStreak = player.streak;
      }
    } else {
      player.streak = 0;
    }

    int points = scoreCalculator.calculatePoints(
      isCorrect: isCorrect,
      timeUsedMs: usedMs,
      timeLimitMs: timeLimitMs,
      streak: player.streak,
    );

    player.addAnswer(PlayerAnswer(
      answer: answer,
      isCorrect: isCorrect,
      points: points,
      timeMs: usedMs,
    ));
  }

  /// The attempt as it stands now. Questions not answered yet count as
  /// wrong and use the full time, the same as quitting the game.
  ChallengeAttempt buildAttempt() {
    int unanswered = questions.length - player.answers.length;
    return ChallengeAttempt(
      challengeId: challenge.id,
      uid: uid,
      category: challenge.category,
      difficulty: challenge.difficulty,
      points: player.score,
      correct: player.correctCount,
      totalQuestions: questions.length,
      timeMs: player.totalTimeMs + unanswered * timeLimitMs,
      bestStreak: player.bestStreak,
      playedAt: _startedAt,
    );
  }

  /// Saves run one after another so an older save never overwrites a
  /// newer one.
  void _queueSave() {
    ChallengeAttemptStore? store = attemptStore;
    if (store == null) {
      return;
    }
    ChallengeAttempt attempt = buildAttempt();
    List<PlayerAnswer> answers = List.of(player.answers);
    _lastSave = _lastSave.then((_) async {
      try {
        await store.save(attempt, questions, answers);
      } catch (e) {
        debugPrint('Could not save the challenge attempt: $e');
      }
    });
  }

  /// Quitting in the middle: the rest of the questions count as wrong.
  Future<void> forfeit() async {
    if (phase != ChallengePhase.playing) {
      return;
    }
    timer.stop();
    while (player.answers.length < questions.length) {
      player.addAnswer(PlayerAnswer(
        answer: null,
        isCorrect: false,
        points: 0,
        timeMs: timeLimitMs,
      ));
    }
    await submit();
  }

  Future<void> submit() async {
    if (phase == ChallengePhase.submitting ||
        phase == ChallengePhase.submitted ||
        phase == ChallengePhase.savedOffline) {
      return;
    }
    timer.stop();
    phase = ChallengePhase.submitting;
    errorMessage = null;
    _update();

    _queueSave();
    await _lastSave;
    await _upload();
  }

  /// The "Try again now" button on the saved-offline screen.
  Future<void> retryUpload() async {
    if (phase != ChallengePhase.savedOffline) {
      return;
    }
    phase = ChallengePhase.submitting;
    _update();
    await _upload();
  }

  Future<void> _upload() async {
    ChallengeAttempt attempt = buildAttempt();
    bool removeLocal = false;
    try {
      await challengeService
          .submitScore(
            challengeId: attempt.challengeId,
            uid: uid,
            points: attempt.points,
            correct: attempt.correct,
            timeMs: attempt.timeMs,
            bestStreak: attempt.bestStreak,
          )
          .timeout(uploadTimeout);
      phase = ChallengePhase.submitted;
      removeLocal = true;
    } on ChallengeException catch (e) {
      errorMessage = e.message;
      phase = ChallengePhase.error;
      removeLocal = true;
    } catch (e) {
      debugPrint('Challenge score kept on the phone: $e');
      if (attemptStore == null) {
        errorMessage = 'Could not send your score. Check your connection.';
        phase = ChallengePhase.error;
      } else {
        phase = ChallengePhase.savedOffline;
      }
    }

    if (removeLocal && attemptStore != null) {
      try {
        await attemptStore!.remove(challenge.id, uid);
      } catch (e) {
        debugPrint('Could not clear the saved attempt: $e');
      }
    }
    _update();
    onFinished?.call();
  }

  void _update() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    timer.stop();
    onClosed?.call();
    super.dispose();
  }
}
