import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/score_calculator.dart';

// The expected points are worked out by hand from the rules in the project
// document, not with the constants of ScoreCalculator:
//   100 for a right answer
//   + up to 50 for speed (all of it at 0 s, half at 10 s, none at 20 s)
//   + 10 for each right answer in a row after the first, at most 50

const int _limitMs = 20000;

void main() {
  final ScoreCalculator calculator = ScoreCalculator();

  int points({bool isCorrect = true, int timeUsedMs = 0, int streak = 1}) {
    return calculator.calculatePoints(
      isCorrect: isCorrect,
      timeUsedMs: timeUsedMs,
      timeLimitMs: _limitMs,
      streak: streak,
    );
  }

  group('speed bonus of a first right answer', () {
    test('answered at once: 150', () {
      expect(points(timeUsedMs: 0), 150);
    });

    test('answered after 10 of 20 seconds: 125', () {
      expect(points(timeUsedMs: 10000), 125);
    });

    test('answered at the last moment: 100', () {
      expect(points(timeUsedMs: 20000), 100);
    });

    test('is rounded to a whole number of points', () {
      // 9.7 s left is 24.25 points, 9.9 s left is 24.75 points.
      expect(points(timeUsedMs: 10300), 124);
      expect(points(timeUsedMs: 10100), 125);
    });

    test('never goes below 0 or above 50', () {
      expect(points(timeUsedMs: 25000), 100);
      expect(points(timeUsedMs: -3000), 150);
    });

    test('depends on the time limit of the game', () {
      expect(
        calculator.calculatePoints(
          isCorrect: true,
          timeUsedMs: 5000,
          timeLimitMs: 10000,
          streak: 1,
        ),
        125,
      );
    });
  });

  group('streak bonus of an immediate right answer', () {
    const Map<int, int> expected = {
      0: 150,
      1: 150,
      2: 160,
      3: 170,
      4: 180,
      5: 190,
      6: 200,
      7: 200,
      50: 200,
    };
    expected.forEach((streak, total) {
      test('streak $streak: $total', () {
        expect(points(streak: streak), total);
      });
    });

    test('is added to the speed bonus', () {
      // 100 + 25 for speed + 20 for the third answer in a row.
      expect(points(timeUsedMs: 10000, streak: 3), 145);
      // The slowest answer of a long streak.
      expect(points(timeUsedMs: 20000, streak: 6), 150);
    });
  });

  group('a wrong or timed-out answer', () {
    test('gets 0', () {
      expect(points(isCorrect: false, timeUsedMs: 5000, streak: 0), 0);
      expect(points(isCorrect: false, timeUsedMs: 20000, streak: 0), 0);
    });

    test('gets 0 even when it is fast and the streak is high', () {
      expect(points(isCorrect: false, timeUsedMs: 0, streak: 10), 0);
    });
  });
}
