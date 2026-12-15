/// One row of a leaderboard.
class LeaderboardEntry {
  final String uid;
  final String nickname;
  final int points;

  LeaderboardEntry({
    required this.uid,
    required this.nickname,
    required this.points,
  });
}

/// The top players plus the current player's own points and rank.
class Leaderboard {
  final List<LeaderboardEntry> entries;
  final int myPoints;

  /// Null when the player has no entry (for example no games this week).
  final int? myRank;

  Leaderboard({
    required this.entries,
    required this.myPoints,
    required this.myRank,
  });

  /// Ranks for [points] sorted from high to low. Equal points share a
  /// rank and the next rank is skipped: 100, 90, 90, 80 -> 1, 2, 2, 4.
  static List<int> sharedRanks(List<int> points) {
    List<int> ranks = [];
    for (int i = 0; i < points.length; i++) {
      if (i > 0 && points[i] == points[i - 1]) {
        ranks.add(ranks[i - 1]);
      } else {
        ranks.add(i + 1);
      }
    }
    return ranks;
  }
}
