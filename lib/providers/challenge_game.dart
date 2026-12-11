import 'package:flutter/foundation.dart';

import '../models/challenge.dart';
import '../models/player.dart';
import '../models/question.dart';
import '../services/challenge_service.dart';
import '../services/question_timer.dart';
import '../services/score_calculator.dart';

enum ChallengePhase { ready, playing, submitting, submitted, error }

class ChallengeGame extends ChangeNotifier {
  static const int timeLimitSeconds = 20;
  static const Duration feedbackTime = Duration(milliseconds: 900);

  final Challenge challenge;
  final String uid;
  final ChallengeService challengeService;
  final ScoreCalculator scoreCalculator;
  final Player player;
  final QuestionTimer timer = QuestionTimer(timeLimitSeconds);

  ChallengePhase phase = ChallengePhase.ready;
  int currentQuestionIndex = 0;
  bool answered = false;
  String? selectedAnswer;
  String? errorMessage;
  bool _disposed = false;

  ChallengeGame({
    required this.challenge,
    required this.uid,
    required String nickname,
    required this.challengeService,
    ScoreCalculator? scoreCalculator,
  })  : player = Player(nickname),
        scoreCalculator = scoreCalculator ?? ScoreCalculator();

  List<Question> get questions => challenge.questions;

  Question get currentQuestion => questions[currentQuestionIndex];

  int get timeLimitMs => timeLimitSeconds * 1000;

  int get secondsLeft => timer.secondsLeft;

  void start() {
    if (phase != ChallengePhase.ready) {
      return;
    }
    phase = ChallengePhase.playing;
    _startQuestion();
    _update();
  }

  void _startQuestion() {
    answered = false;
    selectedAnswer = null;
    timer.start(onTick: _update, onTimeUp: () => chooseAnswer(null));
  }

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
        phase == ChallengePhase.submitted) {
      return;
    }
    phase = ChallengePhase.submitting;
    errorMessage = null;
    _update();

    try {
      await challengeService.submitScore(
        challengeId: challenge.id,
        uid: uid,
        points: player.score,
        correct: player.correctCount,
        timeMs: player.totalTimeMs,
        bestStreak: player.bestStreak,
      );
      phase = ChallengePhase.submitted;
    } on ChallengeException catch (e) {
      errorMessage = e.message;
      phase = ChallengePhase.error;
    } catch (e) {
      errorMessage = 'Could not send your score. Check your connection.';
      phase = ChallengePhase.error;
    }
    _update();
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
    super.dispose();
  }
}
