/// What gets saved when a solo game ends.
class SoloGameSummary {
  final String gameId;
  final String uid;
  final String? category;
  final String? difficulty;
  final int points;
  final int correct;
  final int totalQuestions;
  final int timeMs;
  final int bestStreak;

  const SoloGameSummary({
    required this.gameId,
    required this.uid,
    required this.category,
    required this.difficulty,
    required this.points,
    required this.correct,
    required this.totalQuestions,
    required this.timeMs,
    required this.bestStreak,
  });
}
