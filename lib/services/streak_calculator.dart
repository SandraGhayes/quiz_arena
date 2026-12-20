/// How many days in a row the player has played.
class Streak {
  /// Days in a row, counted back from today. Today only counts once the
  /// player has played; until then the streak that ended yesterday is still
  /// alive.
  final int current;

  /// The longest run of days in all the saved games.
  final int best;

  final bool playedToday;

  const Streak({
    required this.current,
    required this.best,
    required this.playedToday,
  });

  static const Streak none = Streak(current: 0, best: 0, playedToday: false);

  /// A streak that will be lost at midnight unless the player plays today.
  bool get endsTonight => current > 0 && !playedToday;
}

/// Works out the [Streak] from the times games were played. It only looks at
/// the calendar day (in the phone's time zone), so playing at 23:50 and at
/// 00:10 are two different days.
abstract final class StreakCalculator {
  static Streak calculate(
    Iterable<DateTime> playTimes, {
    required DateTime now,
  }) {
    final int today = dayNumber(now);
    // A game dated after now (a wrong clock) is ignored.
    final Set<int> days = {
      for (DateTime time in playTimes)
        if (dayNumber(time) <= today) dayNumber(time),
    };
    if (days.isEmpty) {
      return Streak.none;
    }

    final bool playedToday = days.contains(today);
    int day = playedToday ? today : today - 1;
    int current = 0;
    while (days.contains(day)) {
      current++;
      day--;
    }

    return Streak(
      current: current,
      best: _longestRun(days),
      playedToday: playedToday,
    );
  }

  static int _longestRun(Set<int> days) {
    final List<int> sorted = days.toList()..sort();
    int best = 1;
    int run = 1;
    for (int i = 1; i < sorted.length; i++) {
      run = sorted[i] == sorted[i - 1] + 1 ? run + 1 : 1;
      if (run > best) {
        best = run;
      }
    }
    return best;
  }

  /// Days since 1970 of the local calendar date. Built from the date parts
  /// in UTC, so a day with 23 or 25 hours (daylight saving) still counts as
  /// exactly one day.
  static int dayNumber(DateTime time) {
    final DateTime local = time.toLocal();
    return DateTime.utc(
          local.year,
          local.month,
          local.day,
        ).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
  }
}
