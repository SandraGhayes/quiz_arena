import 'dart:math';

/// The scoring rules shared by every game mode.
class ScoreCalculator {
  static const int basePoints = 100;
  static const int maxSpeedBonus = 50;
  static const int streakBonusStep = 10;
  static const int maxStreakBonus = 50;

  /// 100 points for a correct answer, up to +50 for answering fast, and
  /// +10 for each answer in a streak after the first (at most +50).
  /// A wrong or timed-out answer gets 0.
  int calculatePoints({
    required bool isCorrect,
    required int timeUsedMs,
    required int timeLimitMs,
    required int streak,
  }) {
    if (!isCorrect) {
      return 0;
    }

    int timeLeftMs = (timeLimitMs - timeUsedMs).clamp(0, timeLimitMs);
    int speedBonus = (maxSpeedBonus * timeLeftMs / timeLimitMs).round();

    int streakBonus = 0;
    if (streak >= 2) {
      streakBonus = min((streak - 1) * streakBonusStep, maxStreakBonus);
    }

    return basePoints + speedBonus + streakBonus;
  }

  /// Sort order for two results: more points first, then the faster total
  /// time. Returns 0 only for a real tie (same points and same time).
  static int compareResults(
    int pointsA,
    int timeMsA,
    int pointsB,
    int timeMsB,
  ) {
    if (pointsA != pointsB) {
      return pointsB.compareTo(pointsA);
    }
    return timeMsA.compareTo(timeMsB);
  }
}
