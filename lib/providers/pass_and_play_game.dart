import 'package:flutter/foundation.dart';

import '../models/player.dart';
import '../models/question.dart';
import '../services/question_source.dart';
import '../services/score_calculator.dart';

enum GamePhase { loading, error, handoff, playing, finished }

class PassAndPlayGame extends ChangeNotifier {
  static const int timeLimitSeconds = 20;

  final QuestionSource questionSource;
  final ScoreCalculator scoreCalculator;
  final int questionCount;
  final List<Player> players;

  List<Question> questions = [];
  GamePhase phase = GamePhase.loading;
  int currentPlayerIndex = 0;
  int currentQuestionIndex = 0;
  String? errorMessage;
  bool _disposed = false;

  PassAndPlayGame({
    required List<String> playerNames,
    required this.questionCount,
    required this.questionSource,
    ScoreCalculator? scoreCalculator,
  })  : players = playerNames.map((name) => Player(name)).toList(),
        scoreCalculator = scoreCalculator ?? ScoreCalculator();

  Player get currentPlayer => players[currentPlayerIndex];

  Question get currentQuestion => questions[currentQuestionIndex];

  int get timeLimitMs => timeLimitSeconds * 1000;

  bool get isLastPlayer => currentPlayerIndex == players.length - 1;

  List<Player> get rankedPlayers {
    List<Player> sorted = List.of(players);
    sorted.sort((a, b) {
      if (a.score != b.score) {
        return b.score.compareTo(a.score);
      }
      return a.totalTimeMs.compareTo(b.totalTimeMs);
    });
    return sorted;
  }

  List<Player> get winners {
    Player best = rankedPlayers.first;
    return players
        .where((player) =>
            player.score == best.score &&
            player.totalTimeMs == best.totalTimeMs)
        .toList();
  }

  Future<void> loadQuestions() async {
    try {
      List<Question> loaded =
          await questionSource.getQuestions(amount: questionCount);
      if (loaded.isEmpty) {
        errorMessage = 'No questions were found.';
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
    _update();
  }

  void submitAnswer(String? answer, int timeUsedMs) {
    if (phase != GamePhase.playing) {
      return;
    }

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

    if (currentQuestionIndex < questions.length - 1) {
      currentQuestionIndex++;
    } else if (!isLastPlayer) {
      currentQuestionIndex = 0;
      currentPlayerIndex++;
      phase = GamePhase.handoff;
    } else {
      phase = GamePhase.finished;
    }

    _update();
  }

  Future<void> restart() async {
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
    super.dispose();
  }
}
