import 'game_result.dart';

class CategoryStats {
  int games = 0;
  int correct = 0;
  int questions = 0;

  double get accuracy => questions == 0 ? 0 : correct / questions;
}

class PlayerStats {
  int gamesPlayed = 0;
  int wins = 0;
  int losses = 0;
  int ties = 0;
  int correct = 0;
  int questions = 0;
  int bestStreak = 0;
  int totalPoints = 0;
  Map<String, CategoryStats> categories = {};

  PlayerStats(List<GameResult> results) {
    for (GameResult result in results) {
      gamesPlayed++;
      correct += result.correct;
      questions += result.totalQuestions;
      totalPoints += result.points;
      if (result.bestStreak > bestStreak) {
        bestStreak = result.bestStreak;
      }

      if (result.outcome == GameResult.win) {
        wins++;
      } else if (result.outcome == GameResult.loss) {
        losses++;
      } else if (result.outcome == GameResult.tie) {
        ties++;
      }

      String category = result.category ?? 'Mixed';
      CategoryStats stats = categories.putIfAbsent(category, CategoryStats.new);
      stats.games++;
      stats.correct += result.correct;
      stats.questions += result.totalQuestions;
    }
  }

  double get accuracy => questions == 0 ? 0 : correct / questions;
}
