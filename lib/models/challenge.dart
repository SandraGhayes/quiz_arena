import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/score_calculator.dart';
import 'game_result.dart';
import 'question.dart';

/// One player's submitted score in a challenge.
class ChallengeScore {
  final int points;
  final int correct;
  final int timeMs;

  ChallengeScore({
    required this.points,
    required this.correct,
    required this.timeMs,
  });

  factory ChallengeScore.fromMap(Map<String, dynamic> map) {
    return ChallengeScore(
      points: (map['points'] ?? 0) as int,
      correct: (map['correct'] ?? 0) as int,
      timeMs: (map['timeMs'] ?? 0) as int,
    );
  }
}

/// A friend challenge as stored in challenges/{id}.
/// Status goes pending -> accepted -> completed, or pending -> declined.
class Challenge {
  static const String pending = 'pending';
  static const String accepted = 'accepted';
  static const String completed = 'completed';
  static const String declined = 'declined';

  final String id;
  final String fromUid;
  final String fromNickname;
  final String toUid;
  final String toNickname;
  final String status;
  final String? category;
  final String? difficulty;
  final List<Question> questions;
  final Map<String, ChallengeScore> scores;
  final String? winnerUid;
  final DateTime? createdAt;

  /// Players who pressed Start. Someone who started but never sent a
  /// score can't play again, even on another phone.
  final List<String> startedBy;

  Challenge({
    this.startedBy = const [],
    required this.id,
    required this.fromUid,
    required this.fromNickname,
    required this.toUid,
    required this.toNickname,
    required this.status,
    required this.category,
    required this.difficulty,
    required this.questions,
    required this.scores,
    required this.winnerUid,
    required this.createdAt,
  });

  factory Challenge.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return Challenge.fromMap(doc.id, doc.data() ?? {});
  }

  factory Challenge.fromMap(String id, Map<String, dynamic> data) {
    List<Question> questions = [];
    for (var item in (data['questions'] ?? []) as List) {
      questions.add(Question.fromMap(Map<String, dynamic>.from(item as Map)));
    }

    Map<String, ChallengeScore> scores = {};
    Map rawScores = (data['scores'] ?? {}) as Map;
    rawScores.forEach((uid, value) {
      scores[uid as String] =
          ChallengeScore.fromMap(Map<String, dynamic>.from(value as Map));
    });

    Timestamp? created = data['createdAt'] as Timestamp?;

    return Challenge(
      id: id,
      fromUid: (data['fromUid'] ?? '') as String,
      fromNickname: (data['fromNickname'] ?? '') as String,
      toUid: (data['toUid'] ?? '') as String,
      toNickname: (data['toNickname'] ?? '') as String,
      status: (data['status'] ?? pending) as String,
      category: data['category'] as String?,
      difficulty: data['difficulty'] as String?,
      questions: questions,
      scores: scores,
      winnerUid: data['winnerUid'] as String?,
      createdAt: created?.toDate(),
      startedBy: List<String>.from((data['startedBy'] ?? []) as List),
    );
  }

  /// Compares two finished scores with the same rule as pass-and-play:
  /// more points wins, then the faster total time. Returns the winner's
  /// uid, or null for a tie.
  static String? pickWinner(
    String uidA,
    ChallengeScore scoreA,
    String uidB,
    ChallengeScore scoreB,
  ) {
    int comparison = ScoreCalculator.compareResults(
      scoreA.points,
      scoreA.timeMs,
      scoreB.points,
      scoreB.timeMs,
    );
    if (comparison < 0) {
      return uidA;
    }
    if (comparison > 0) {
      return uidB;
    }
    return null;
  }

  /// The history outcome ("win", "loss" or "tie") for [uid].
  static String outcomeFor(String uid, String? winnerUid) {
    if (winnerUid == null) {
      return GameResult.tie;
    }
    return winnerUid == uid ? GameResult.win : GameResult.loss;
  }

  bool get isCompleted => status == completed;

  bool get isDeclined => status == declined;

  bool get isTie => isCompleted && winnerUid == null;

  bool hasSubmitted(String uid) => scores.containsKey(uid);

  String opponentUid(String myUid) => myUid == fromUid ? toUid : fromUid;

  String opponentNickname(String myUid) =>
      myUid == fromUid ? toNickname : fromNickname;

  String nicknameOf(String uid) => uid == fromUid ? fromNickname : toNickname;

  bool hasStarted(String uid) => startedBy.contains(uid);

  /// True for challenges [uid] sent, false for ones they received.
  bool isSentBy(String uid) => fromUid == uid;

  /// The player pressed Start but no score ever arrived (for example the
  /// app was closed on another phone). They have to send a forfeit.
  bool leftUnfinished(String uid) {
    return hasStarted(uid) && !hasSubmitted(uid) && !isCompleted && !isDeclined;
  }

  /// The sender can play straight away; the friend after accepting.
  /// Nobody can play twice.
  bool canPlay(String uid) {
    if (hasSubmitted(uid) || hasStarted(uid)) {
      return false;
    }
    if (uid == fromUid) {
      return status == pending || status == accepted;
    }
    return status == accepted;
  }

  bool canRespond(String uid) => uid == toUid && status == pending;

  /// Short status line for the challenge list, from [uid]'s point of view.
  String statusText(String uid) {
    String opponent = opponentNickname(uid);
    if (isDeclined) {
      return uid == toUid ? 'You declined' : '$opponent declined';
    }
    if (isCompleted) {
      if (isTie) {
        return "It's a tie";
      }
      return winnerUid == uid ? 'You won' : 'You lost';
    }
    if (canRespond(uid)) {
      return 'New challenge from $opponent';
    }
    if (canPlay(uid)) {
      return 'Your turn to play';
    }
    if (leftUnfinished(uid)) {
      return 'You left this challenge without finishing';
    }
    if (status == pending && !hasSubmitted(toUid)) {
      return 'Waiting for $opponent to accept';
    }
    return 'Waiting for $opponent to play';
  }
}
