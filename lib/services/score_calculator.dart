import 'dart:math';

class ScoreCalculator {
  static const int basePoints = 100;
  static const int maxSpeedBonus = 50;
  static const int streakBonusStep = 10;
  static const int maxStreakBonus = 50;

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
