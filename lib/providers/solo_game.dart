import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/player.dart';
import '../models/question.dart';
import '../models/solo_game_summary.dart';
import '../services/api/api_exceptions.dart';
import '../services/cached_question_source.dart';
import '../services/question_source.dart';
import '../services/question_timer.dart';
import '../services/score_calculator.dart';
import '../services/solo_result_saver.dart';
import '../services/sound_service.dart';

enum SoloPhase { setup, loading, countdown, playing, finished, error }

enum SaveState { idle, saving, saved, failed }

/// One player answering timed questions alone. Same rules as
/// PassAndPlayGame: 20 seconds per question, points from ScoreCalculator,
/// and a pause showing the right answer before the next question. The pause
/// is longer here, so the player has time to read the result.
class SoloGame extends ChangeNotifier {
  static const int timeLimitSeconds = 20;
  static const int countdownSeconds = 3;

  /// The whole countdown: 3, 2, 1 and Go!, one second each.
  static const Duration countdownTime = Duration(seconds: countdownSeconds + 1);
  static const Duration feedbackTime = Duration(milliseconds: 2500);

  final QuestionSource questionSource;
  final ScoreCalculator scoreCalculator;
  final String? category;
  final String? difficulty;
  final String? unsavedMessage;
  final String? savedMessage;
  final int questionCount;

  final String? uid;
  final SoloResultSaver? resultSaver;

  /// Null plays no sounds.
  final SoundService? sounds;
  SaveState saveState = SaveState.idle;
  String? _gameId;
  final QuestionTimer timer = QuestionTimer(timeLimitSeconds);
  final Player player = Player('You');
  final Random _random;

  // Lifelines: each one can be used once per game.
  bool fiftyFiftyUsed = false;
  bool skipUsed = false;

  /// Wrong answers removed by 50/50 for the current question.
  final Set<String> hiddenAnswers = {};

  List<Question> questions = [];
  SoloPhase phase = SoloPhase.setup;
  int currentQuestionIndex = 0;

  /// 3, 2, 1, then 0 for "Go!".
  int countdown = countdownSeconds;
  Timer? _countdownTimer;
  bool answered = false;
  String? selectedAnswer;
  String? errorMessage;
  bool _disposed = false;

  // Goes up on every restart, so a feedback delay from the old game
  // can't move the new game forward.
  int _round = 0;

  SoloGame({
    required this.questionSource,
    required this.questionCount,
    this.category,
    this.uid,
    this.resultSaver,
    this.sounds,
    this.difficulty,
    this.unsavedMessage,
    this.savedMessage,
    ScoreCalculator? scoreCalculator,
    Random? random,
  }) : scoreCalculator = scoreCalculator ?? ScoreCalculator(),
       _random = random ?? Random();

  Question get currentQuestion => questions[currentQuestionIndex];

  int get timeLimitMs => timeLimitSeconds * 1000;

  int get secondsLeft => timer.secondsLeft;

  bool get isLastQuestion => currentQuestionIndex == questions.length - 1;

  bool get canUseFiftyFifty =>
      phase == SoloPhase.playing && !answered && !fiftyFiftyUsed;

  bool get canUseSkip => phase == SoloPhase.playing && !answered && !skipUsed;

  /// Hides two random wrong answers. Never the correct one.
  void useFiftyFifty() {
    if (!canUseFiftyFifty) {
      return;
    }
    List<String> wrong = List.of(currentQuestion.incorrectAnswers)
      ..shuffle(_random);
    hiddenAnswers.addAll(wrong.take(2));
    fiftyFiftyUsed = true;
    _update();
  }

  /// Moves on without answering: 0 points, and the streak stays as it is
  /// (it doesn't grow and isn't lost).
  void useSkip() {
    if (!canUseSkip) {
      return;
    }
    int usedMs = timer.stop().clamp(0, timeLimitMs);
    skipUsed = true;
    answered = true;
    player.addAnswer(
      PlayerAnswer(
        answer: null,
        isCorrect: false,
        points: 0,
        timeMs: usedMs,
        skipped: true,
      ),
    );
    // No sound here: a skip is neither right nor wrong.
    _update();
    _nextAfterFeedback();
  }

  Future<void> start() async {
    if (phase != SoloPhase.setup) {
      return;
    }
    await _load();
  }

  Future<void> _load() async {
    phase = SoloPhase.loading;
    _update();
    try {
      List<Question> loaded = await questionSource.getQuestions(
        amount: questionCount,
        category: category,
        difficulty: difficulty,
      );
      if (_disposed) {
        return;
      }
      if (loaded.isEmpty) {
        errorMessage = 'No questions were found.';
        phase = SoloPhase.error;
      } else {
        questions = loaded;
        _startCountdown();
      }
    } on ApiException catch (e) {
      _fail(e.message);
    } on OfflineQuestionsException catch (e) {
      _fail(e.message);
    } catch (e) {
      _fail('Could not load questions. Please try again.');
    }
    _update();
  }

  void _fail(String message) {
    errorMessage = message;
    phase = SoloPhase.error;
  }

  /// The first question and its timer only start when this is over.
  void _startCountdown() {
    _countdownTimer?.cancel();
    countdown = countdownSeconds;
    phase = SoloPhase.countdown;
    sounds?.playTick();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (countdown > 0) {
        countdown--;
        if (countdown > 0) {
          sounds?.playTick();
        } else {
          sounds?.playGo();
        }
      } else {
        timer.cancel();
        phase = SoloPhase.playing;
        _startQuestion();
      }
      _update();
    });
  }

  void _startQuestion() {
    answered = false;
    selectedAnswer = null;
    hiddenAnswers.clear();
    timer.start(onTick: _update, onTimeUp: () => chooseAnswer(null));
  }

  /// [answer] is null when the time ran out.
  void chooseAnswer(String? answer) {
    if (phase != SoloPhase.playing || answered) {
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
    _nextAfterFeedback();
  }

  void _nextAfterFeedback() {
    int round = _round;
    Future.delayed(feedbackTime, () {
      if (round == _round) {
        _goToNextQuestion();
      }
    });
  }

  void _goToNextQuestion() {
    if (_disposed || phase != SoloPhase.playing) {
      return;
    }
    if (!isLastQuestion) {
      currentQuestionIndex++;
      _startQuestion();
    } else {
      phase = SoloPhase.finished;
      saveResult();
    }
    _update();
  }

  void _recordAnswer(String? answer, int timeUsedMs) {
    bool isCorrect = currentQuestion.isCorrect(answer);
    int usedMs = timeUsedMs.clamp(0, timeLimitMs);

    if (isCorrect) {
      player.streak++;
      if (player.streak > player.bestStreak) {
        player.bestStreak = player.streak;
      }
      sounds?.playCorrect();
    } else {
      player.streak = 0;
      sounds?.playWrong();
    }

    int points = scoreCalculator.calculatePoints(
      isCorrect: isCorrect,
      timeUsedMs: usedMs,
      timeLimitMs: timeLimitMs,
      streak: player.streak,
    );

    player.addAnswer(
      PlayerAnswer(
        answer: answer,
        isCorrect: isCorrect,
        points: points,
        timeMs: usedMs,
      ),
    );
  }

  bool get canSave => uid != null && resultSaver != null;

  /// Saves the finished game once. Called automatically at the end; the
  /// results screen can call it again after a failure. Errors are kept in
  /// [saveState] and never stop the game.
  Future<void> saveResult() async {
    if (phase != SoloPhase.finished ||
        !canSave ||
        saveState == SaveState.saving ||
        saveState == SaveState.saved) {
      return;
    }
    int round = _round;
    saveState = SaveState.saving;
    _update();
    try {
      _gameId ??= resultSaver!.newGameId();
      await resultSaver!.save(
        SoloGameSummary(
          gameId: _gameId!,
          uid: uid!,
          category: category,
          difficulty: difficulty,
          points: player.score,
          correct: player.correctCount,
          totalQuestions: questions.length,
          timeMs: player.totalTimeMs,
          bestStreak: player.bestStreak,
          questions: List.of(questions),
          answers: List.of(player.answers),
        ),
      );
      if (round == _round) saveState = SaveState.saved;
    } catch (e) {
      debugPrint('Could not save the solo result: $e');
      if (round == _round) saveState = SaveState.failed;
    }
    _update();
  }

  /// Plays again with the same category, difficulty and question count.
  Future<void> restart() async {
    _round++;
    _countdownTimer?.cancel();
    timer.stop();
    answered = false;
    selectedAnswer = null;
    player.reset();
    saveState = SaveState.idle;
    _gameId = null;
    fiftyFiftyUsed = false;
    skipUsed = false;
    hiddenAnswers.clear();
    questions = [];
    currentQuestionIndex = 0;
    errorMessage = null;
    await _load();
  }

  void _update() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _countdownTimer?.cancel();
    timer.stop();
    super.dispose();
  }
}
