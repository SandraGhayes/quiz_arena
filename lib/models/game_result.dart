import 'package:cloud_firestore/cloud_firestore.dart';

/// One game in the match history (a solo game or a challenge).
class GameResult {
  static const String solo = 'solo';
  static const String challenge = 'challenge';

  static const String win = 'win';
  static const String loss = 'loss';
  static const String tie = 'tie';

  /// The challenger already played, then the friend declined. The game is
  /// kept in history but counts as neither a win nor a loss.
  static const String declined = 'declined';

  final String id;
  final String mode;
  final String? category;
  final String? difficulty;
  final int points;
  final int correct;
  final int totalQuestions;
  final int timeMs;
  final int bestStreak;
  final String? outcome;
  final String? opponentNickname;
  final DateTime? createdAt;

  /// True for a game read from the phone that hasn't reached Firestore yet.
  final bool waitingToUpload;

  GameResult({
    this.waitingToUpload = false,
    required this.id,
    required this.mode,
    required this.category,
    required this.difficulty,
    required this.points,
    required this.correct,
    required this.totalQuestions,
    required this.timeMs,
    required this.bestStreak,
    required this.outcome,
    required this.opponentNickname,
    required this.createdAt,
  });

  factory GameResult.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return GameResult.fromMap(doc.id, doc.data() ?? {});
  }

  factory GameResult.fromMap(String id, Map<String, dynamic> data) {
    Timestamp? created = data['createdAt'] as Timestamp?;

    return GameResult(
      id: id,
      mode: (data['mode'] ?? solo) as String,
      category: data['category'] as String?,
      difficulty: data['difficulty'] as String?,
      points: (data['points'] ?? 0) as int,
      correct: (data['correct'] ?? 0) as int,
      totalQuestions: (data['totalQuestions'] ?? 0) as int,
      timeMs: (data['timeMs'] ?? 0) as int,
      bestStreak: (data['bestStreak'] ?? 0) as int,
      outcome: data['outcome'] as String?,
      opponentNickname: data['opponentNickname'] as String?,
      createdAt: created?.toDate(),
    );
  }

  bool get isChallenge => mode == challenge;

  String get resultText {
    if (waitingToUpload) {
      return isChallenge ? 'Challenge, waiting to upload' : 'Waiting to upload';
    }
    if (!isChallenge) {
      return 'Solo game';
    }
    if (outcome == win) {
      return 'Won';
    }
    if (outcome == loss) {
      return 'Lost';
    }
    if (outcome == tie) {
      return 'Tie';
    }
    if (outcome == declined) {
      return 'Declined by opponent';
    }
    return 'Waiting for opponent';
  }
}
