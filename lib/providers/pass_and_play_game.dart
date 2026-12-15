import 'package:flutter/foundation.dart';

import '../models/player.dart';
import '../models/question.dart';
import '../services/question_source.dart';
import '../services/question_timer.dart';
import '../services/score_calculator.dart';

/// loading -> handoff -> playing -> handoff (next player) -> ... -> finished.
/// error is used when the questions can't be loaded.
enum GamePhase { loading, error, handoff, playing, finished }

/// The view-model for a pass-and-play match: 2-4 players on one phone,
/// each answering the same questions on their own turn.
/// Scores are not saved anywhere and never go on the leaderboards, because
/// we can't tell who is holding the phone.
class PassAndPlayGame extends ChangeNotifier {
  static const int timeLimitSeconds = 20;
  static const Duration feedbackTime = Duration(milliseconds: 900);

  final QuestionSource questionSource;
  final ScoreCalculator scoreCalculator;
  final int questionCount;
  final String? category;
  final String? difficulty;
  final List<Player> players;
  final QuestionTimer timer = QuestionTimer(timeLimitSeconds);

  List<Question> questions = [];
  GamePhase phase = GamePhase.loading;
  int currentPlayerIndex = 0;
  int currentQuestionIndex = 0;
  bool answered = false;
  String? selectedAnswer;
  String? errorMessage;
  bool _disposed = false;

  PassAndPlayGame({
    required List<String> playerNames,
    required this.questionCount,
    required this.questionSource,
    this.category,
    this.difficulty,
    ScoreCalculator? scoreCalculator,
  })  : players = playerNames.map((name) => Player(name)).toList(),
        scoreCalculator = scoreCalculator ?? ScoreCalculator();

  Player get currentPlayer => players[currentPlayerIndex];

  Question get currentQuestion => questions[currentQuestionIndex];

  int get timeLimitMs => timeLimitSeconds * 1000;

  int get secondsLeft => timer.secondsLeft;

  bool get isLastPlayer => currentPlayerIndex == players.length - 1;

  /// Players from first to last place (points, then faster total time).
  List<Player> get rankedPlayers {
    List<Player> sorted = List.of(players);
    sorted.sort((a, b) => ScoreCalculator.compareResults(
        a.score, a.totalTimeMs, b.score, b.totalTimeMs));
    return sorted;
  }

  /// More than one winner means a tie.
  List<Player> get winners {
    Player best = rankedPlayers.first;
    return players
        .where((player) =>
            ScoreCalculator.compareResults(player.score, player.totalTimeMs,
                best.score, best.totalTimeMs) ==
            0)
        .toList();
  }

  Future<void> loadQuestions() async {
    try {
      List<Question> loaded = await questionSource.getQuestions(
        amount: questionCount,
        category: category,
        difficulty: difficulty,
      );
      if (loaded.isEmpty) {
        errorMessage = 'No questions match these settings. Try other ones.';
        phase = GamePhase.error;
      } else {
        questions = loaded;
        phase = GamePhase.handoff;
      }
    } catch (e) {
      errorMessage = 'Could not load questions. Please try again.';
      phase = GamePhase.error;
    }
    _update();
  }

  void startTurn() {
    if (phase != GamePhase.handoff) {
      return;
    }
    phase = GamePhase.playing;
    _startQuestion();
    _update();
  }

  void _startQuestion() {
    answered = false;
    selectedAnswer = null;
    timer.start(onTick: _update, onTimeUp: () => chooseAnswer(null));
  }

  /// [answer] is null when the time ran out.
  void chooseAnswer(String? answer) {
    if (phase != GamePhase.playing || answered) {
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
    if (_disposed || phase != GamePhase.playing) {
      return;
    }
    if (currentQuestionIndex < questions.length - 1) {
      currentQuestionIndex++;
      _startQuestion();
    } else if (!isLastPlayer) {
      currentQuestionIndex = 0;
      currentPlayerIndex++;
      phase = GamePhase.handoff;
    } else {
      phase = GamePhase.finished;
    }
    _update();
  }

  void _recordAnswer(String? answer, int timeUsedMs) {
    Player player = currentPlayer;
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

  Future<void> restart() async {
    timer.stop();
    answered = false;
    selectedAnswer = null;
    for (Player player in players) {
      player.reset();
    }
    questions = [];
    currentPlayerIndex = 0;
    currentQuestionIndex = 0;
    errorMessage = null;
    phase = GamePhase.loading;
    _update();
    await loadQuestions();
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
