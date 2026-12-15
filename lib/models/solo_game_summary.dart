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

  /// When the game was played. A score uploaded later still counts for
  /// the week it was played in. Null means "now".
  final DateTime? playedAt;

  const SoloGameSummary({
    this.playedAt,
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
