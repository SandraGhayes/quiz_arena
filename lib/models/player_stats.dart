import 'game_result.dart';

/// Totals for one category.
class CategoryStats {
  int games = 0;
  int correct = 0;
  int questions = 0;

  double get accuracy => questions == 0 ? 0 : correct / questions;
}

/// Statistics worked out from the player's match history.
class PlayerStats {
  /// How many recent games the accuracy chart shows.
  static const int recentGameCount = 10;

  int gamesPlayed = 0;
  int wins = 0;
  int losses = 0;
  int ties = 0;
  int correct = 0;
  int questions = 0;
  int bestStreak = 0;
  int totalPoints = 0;
  Map<String, CategoryStats> categories = {};

  /// Accuracy (0 to 1) of the last [recentGameCount] games, oldest first.
  List<double> recentAccuracy = [];

  /// [results] must be sorted newest first, like the history list.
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

    for (GameResult result in results.take(recentGameCount)) {
      double gameAccuracy = result.totalQuestions == 0
          ? 0
          : result.correct / result.totalQuestions;
      recentAccuracy.insert(0, gameAccuracy);
    }
  }

  double get accuracy => questions == 0 ? 0 : correct / questions;

  int get wrong => questions - correct;

  /// Category names, best accuracy first.
  List<String> get categoriesByAccuracy {
    List<String> names = categories.keys.toList();
    names.sort((a, b) {
      int byAccuracy =
          categories[b]!.accuracy.compareTo(categories[a]!.accuracy);
      return byAccuracy != 0 ? byAccuracy : a.compareTo(b);
    });
    return names;
  }
}
