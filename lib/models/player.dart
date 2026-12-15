/// One answer given by a player. [answer] is null when the time ran out.
class PlayerAnswer {
  final String? answer;
  final bool isCorrect;
  final int points;
  final int timeMs;
  // True when the solo Skip lifeline was used on this question.
  final bool skipped;

  PlayerAnswer({
    required this.answer,
    required this.isCorrect,
    required this.points,
    required this.timeMs,
    this.skipped = false,
  });
}

/// A player in a game, with their running score, number correct, total
/// answer time and streaks. Used by pass-and-play, challenges and solo.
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
