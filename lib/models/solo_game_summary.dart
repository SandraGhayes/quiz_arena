import 'player.dart';
import 'question.dart';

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

  /// The questions and the answer given to each one, in order. Saved on
  /// the phone (match_answers) so an old game can show every answer.
  /// Empty when the summary was read back from the upload queue.
  final List<Question> questions;
  final List<PlayerAnswer> answers;

  const SoloGameSummary({
    this.playedAt,
    this.questions = const [],
    this.answers = const [],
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
