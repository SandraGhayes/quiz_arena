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

class Leaderboard {
  final List<LeaderboardEntry> entries;
  final int myPoints;
  final int? myRank;

  Leaderboard({
    required this.entries,
    required this.myPoints,
    required this.myRank,
  });
}
