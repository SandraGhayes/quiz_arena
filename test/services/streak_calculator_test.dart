import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/streak_calculator.dart';

void main() {
  // Saturday 20 December 2026, midday.
  final now = DateTime(2026, 12, 20, 12);

  DateTime day(int daysAgo, [int hour = 10]) =>
      DateTime(2026, 12, 20 - daysAgo, hour);

  group('StreakCalculator', () {
    test('no games gives no streak', () {
      final streak = StreakCalculator.calculate([], now: now);

      expect(streak.current, 0);
      expect(streak.best, 0);
      expect(streak.playedToday, isFalse);
      expect(streak.endsTonight, isFalse);
    });

    test('a game today is a streak of one that is safe tonight', () {
      final streak = StreakCalculator.calculate([day(0)], now: now);

      expect(streak.current, 1);
      expect(streak.playedToday, isTrue);
      expect(streak.endsTonight, isFalse);
    });

    test('days in a row ending today are counted', () {
      final streak = StreakCalculator.calculate([
        day(0),
        day(1),
        day(2),
      ], now: now);

      expect(streak.current, 3);
      expect(streak.best, 3);
    });

    test('nothing yet today keeps yesterday\'s streak alive but ending', () {
      final streak = StreakCalculator.calculate([day(1), day(2)], now: now);

      expect(streak.current, 2);
      expect(streak.playedToday, isFalse);
      expect(streak.endsTonight, isTrue);
    });

    test('a missed day breaks the streak but keeps the best one', () {
      final streak = StreakCalculator.calculate([
        day(0),
        day(1),
        // day 2 missed
        day(3),
        day(4),
        day(5),
        day(6),
      ], now: now);

      expect(streak.current, 2);
      expect(streak.best, 4);
    });

    test('the last game two days ago means no current streak', () {
      final streak = StreakCalculator.calculate([day(2), day(3)], now: now);

      expect(streak.current, 0);
      expect(streak.best, 2);
      expect(streak.endsTonight, isFalse);
    });

    test('several games on one day count as one day', () {
      final streak = StreakCalculator.calculate([
        day(0, 8),
        day(0, 13),
        day(0, 22),
        day(1, 9),
      ], now: now);

      expect(streak.current, 2);
    });

    test('the order of the games does not matter', () {
      final streak = StreakCalculator.calculate([
        day(2),
        day(0),
        day(1),
      ], now: now);

      expect(streak.current, 3);
    });

    test('23:50 and 00:10 are two different days', () {
      final streak = StreakCalculator.calculate([
        DateTime(2026, 12, 19, 23, 50),
        DateTime(2026, 12, 20, 0, 10),
      ], now: DateTime(2026, 12, 20, 9));

      expect(streak.current, 2);
    });

    test('a game dated in the future is ignored', () {
      final streak = StreakCalculator.calculate([
        DateTime(2026, 12, 25, 10),
      ], now: now);

      expect(streak.current, 0);
      expect(streak.best, 0);
    });

    test('counts across a month and a year change', () {
      final streak = StreakCalculator.calculate([
        DateTime(2026, 12, 31, 20),
        DateTime(2027, 1, 1, 20),
        DateTime(2027, 1, 2, 20),
      ], now: DateTime(2027, 1, 2, 21));

      expect(streak.current, 3);
    });

    test('counts across a day with a daylight saving change', () {
      // Local days, so a 23-hour or 25-hour day is still one day.
      final streak = StreakCalculator.calculate([
        DateTime(2026, 3, 28, 12),
        DateTime(2026, 3, 29, 12),
        DateTime(2026, 3, 30, 12),
      ], now: DateTime(2026, 3, 30, 18));

      expect(streak.current, 3);
    });
  });
}
