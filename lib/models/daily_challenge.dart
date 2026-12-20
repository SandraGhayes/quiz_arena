import 'trivia_category.dart';

/// The quiz of the day: the same category and size for every player on a
/// given day. The questions themselves come from Open Trivia DB, which can
/// not pin a question set, so two players may get different questions from
/// the same category.
class DailyChallenge {
  static const int questionCount = 10;

  /// The calendar day (year, month, day only).
  final DateTime day;

  /// Null means any category, used when the category list is not available.
  final String? category;

  const DailyChallenge({required this.day, required this.category});

  String get categoryLabel => category ?? 'Any category';

  /// Picks the category for [day]. The list is sorted by id first, so the
  /// choice does not depend on the order the API or the cache returned it
  /// in, and it moves to the next category every day.
  factory DailyChallenge.forDay(DateTime day, List<TriviaCategory> categories) {
    final DateTime date = DateTime(day.year, day.month, day.day);
    if (categories.isEmpty) {
      return DailyChallenge(day: date, category: null);
    }
    final List<TriviaCategory> sorted = [...categories]
      ..sort((a, b) => a.id.compareTo(b.id));
    final int dayNumber =
        DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    return DailyChallenge(
      day: date,
      category: sorted[dayNumber % sorted.length].name,
    );
  }

  /// "2026-12-20", used as the key of the done flag.
  String get dayKey =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';
}
