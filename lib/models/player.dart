class PlayerAnswer {
  final String? answer;
  final bool isCorrect;
  final int points;
  final int timeMs;

  PlayerAnswer({
    required this.answer,
    required this.isCorrect,
    required this.points,
    required this.timeMs,
  });
}

class Player {
  final String name;
  final List<PlayerAnswer> answers = [];
  int score = 0;
  int correctCount = 0;
  int totalTimeMs = 0;
  int streak = 0;
  int bestStreak = 0;

  Player(this.name);

  void addAnswer(PlayerAnswer answer) {
    answers.add(answer);
    score += answer.points;
    totalTimeMs += answer.timeMs;
    if (answer.isCorrect) {
      correctCount++;
    }
  }

  void reset() {
    answers.clear();
    score = 0;
    correctCount = 0;
    totalTimeMs = 0;
    streak = 0;
    bestStreak = 0;
  }
}
