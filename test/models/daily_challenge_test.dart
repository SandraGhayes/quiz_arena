import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/daily_challenge.dart';
import 'package:quiz_arena/models/trivia_category.dart';

void main() {
  const categories = [
    TriviaCategory(id: 11, name: 'Film'),
    TriviaCategory(id: 9, name: 'General Knowledge'),
    TriviaCategory(id: 10, name: 'Books'),
  ];

  group('DailyChallenge.forDay', () {
    test('the same day always gives the same category', () {
      final a = DailyChallenge.forDay(DateTime(2026, 12, 20, 8), categories);
      final b = DailyChallenge.forDay(DateTime(2026, 12, 20, 23), categories);

      expect(a.category, b.category);
    });

    test('the order of the category list does not change the choice', () {
      final a = DailyChallenge.forDay(DateTime(2026, 12, 20), categories);
      final b = DailyChallenge.forDay(
        DateTime(2026, 12, 20),
        categories.reversed.toList(),
      );

      expect(a.category, b.category);
    });

    test('the category moves on every day and cycles through the list', () {
      final names = [
        for (int i = 0; i < 6; i++)
          DailyChallenge.forDay(
            DateTime(2026, 12, 20 + i),
            categories,
          ).category,
      ];

      expect(names.sublist(0, 3).toSet().length, 3);
      expect(names.sublist(3), names.sublist(0, 3));
    });

    test('an empty list means any category', () {
      final challenge = DailyChallenge.forDay(DateTime(2026, 12, 20), []);

      expect(challenge.category, isNull);
      expect(challenge.categoryLabel, 'Any category');
    });

    test('the day is cut down to the date', () {
      final challenge = DailyChallenge.forDay(
        DateTime(2026, 12, 20, 15, 30),
        categories,
      );

      expect(challenge.day, DateTime(2026, 12, 20));
    });

    test('the day key has a fixed format', () {
      final challenge = DailyChallenge.forDay(DateTime(2026, 3, 5), categories);

      expect(challenge.dayKey, '2026-03-05');
    });

    test('a daily challenge has 10 questions', () {
      expect(DailyChallenge.questionCount, 10);
    });
  });
}
