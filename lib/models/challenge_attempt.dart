/// One player's try at a friend challenge, as it is kept on the phone.
///
/// The attempt is saved in SQLite as soon as the player presses Start and
/// again after every answer, so leaving the app never gives them a second
/// try. It is uploaded when the game ends, or later when the phone is back
/// online.
class ChallengeAttempt {
  final String challengeId;
  final String uid;
  final String? category;
  final String? difficulty;
  final int points;
  final int correct;
  final int totalQuestions;
  final int timeMs;
  final int bestStreak;
  final DateTime playedAt;

  ChallengeAttempt({
    required this.challengeId,
    required this.uid,
    required this.category,
    required this.difficulty,
    required this.points,
    required this.correct,
    required this.totalQuestions,
    required this.timeMs,
    required this.bestStreak,
    required this.playedAt,
  });

  /// Same id as the Firestore result (results/{challengeId}_{uid}), so a
  /// retried upload always lands on the same document.
  String get matchId => matchIdFor(challengeId, uid);

  static String matchIdFor(String challengeId, String uid) {
    return '${challengeId}_$uid';
  }
}
