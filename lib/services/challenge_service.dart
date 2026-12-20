import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/challenge.dart';
import '../models/game_result.dart';
import '../models/question.dart';
import 'leaderboard_service.dart';
import 'user_service.dart';

/// A challenge problem with a message that can be shown to the player.
class ChallengeException implements Exception {
  final String message;

  ChallengeException(this.message);

  @override
  String toString() => message;
}

/// Reads and writes friend challenges in Firestore.
///
/// challenges/{id} holds both players, the status, the stored questions
/// and each player's score. Every player also gets a result document
/// results/{challengeId}_{uid}; the fixed id means a retried upload can
/// never create a second result.
class ChallengeService {
  final FirebaseFirestore _db;
  final LeaderboardService _leaderboard;

  ChallengeService({FirebaseFirestore? db, LeaderboardService? leaderboard})
      : _db = db ?? FirebaseFirestore.instance,
        _leaderboard = leaderboard ?? LeaderboardService(db: db);

  CollectionReference<Map<String, dynamic>> get _challenges =>
      _db.collection('challenges');

  DocumentReference<Map<String, dynamic>> _resultRef(
      String challengeId, String uid) {
    return _db.collection('results').doc('${challengeId}_$uid');
  }

  /// Saves a new pending challenge with the questions already in it, so
  /// both players get exactly the same questions.
  Future<String> createChallenge({
    required UserProfile from,
    required UserProfile to,
    required String? category,
    required String? difficulty,
    required List<Question> questions,
  }) async {
    DocumentReference<Map<String, dynamic>> ref = await _challenges.add({
      'fromUid': from.uid,
      'fromNickname': from.nickname,
      'toUid': to.uid,
      'toNickname': to.nickname,
      'players': [from.uid, to.uid],
      'status': Challenge.pending,
      'category': category,
      'difficulty': difficulty,
      'questions': questions.map((question) => question.toMap()).toList(),
      'scores': <String, dynamic>{},
      'winnerUid': null,
      'createdAt': FieldValue.serverTimestamp(),
      'completedAt': null,
    });
    return ref.id;
  }

  /// Live list of every challenge [uid] sent or received, newest first.
  Stream<List<Challenge>> watchMyChallenges(String uid) {
    return _challenges
        .where('players', arrayContains: uid)
        .snapshots()
        .map((snapshot) {
      List<Challenge> challenges =
          snapshot.docs.map((doc) => Challenge.fromDoc(doc)).toList();
      challenges.sort((a, b) {
        DateTime aTime = a.createdAt ?? DateTime.now();
        DateTime bTime = b.createdAt ?? DateTime.now();
        return bTime.compareTo(aTime);
      });
      return challenges;
    });
  }

  Stream<Challenge?> watchChallenge(String challengeId) {
    return _challenges.doc(challengeId).snapshots().map((doc) {
      if (!doc.exists) {
        return null;
      }
      return Challenge.fromDoc(doc);
    });
  }

  Future<void> accept(String challengeId, String uid) {
    return _respond(challengeId, uid, Challenge.accepted);
  }

  Future<void> decline(String challengeId, String uid) {
    return _respond(challengeId, uid, Challenge.declined);
  }

  /// Records that [uid] pressed Start. Not a transaction on purpose: when
  /// the phone is offline Firestore keeps the write and sends it later.
  Future<void> markStarted(String challengeId, String uid) {
    return _challenges.doc(challengeId).update({
      'startedBy': FieldValue.arrayUnion([uid]),
    });
  }

  Future<void> _respond(String challengeId, String uid, String newStatus) {
    DocumentReference<Map<String, dynamic>> ref = _challenges.doc(challengeId);
    return _db.runTransaction((transaction) async {
      DocumentSnapshot<Map<String, dynamic>> snapshot =
          await transaction.get(ref);
      if (!snapshot.exists) {
        throw ChallengeException('This challenge no longer exists.');
      }
      Challenge challenge = Challenge.fromDoc(snapshot);
      if (!challenge.canRespond(uid)) {
        return;
      }
      transaction.update(ref, {'status': newStatus});
      if (newStatus == Challenge.declined &&
          challenge.hasSubmitted(challenge.fromUid)) {
        transaction.update(_resultRef(challengeId, challenge.fromUid), {
          'outcome': GameResult.declined,
        });
      }
    });
  }

  /// Saves [uid]'s score in one transaction. A second score from the same
  /// player is ignored, so a challenge only counts once. When this is the
  /// second score, the same transaction picks the winner, marks the
  /// challenge completed and adds both players' points to the leaderboards.
  Future<void> submitScore({
    required String challengeId,
    required String uid,
    required int points,
    required int correct,
    required int timeMs,
    required int bestStreak,
  }) {
    DocumentReference<Map<String, dynamic>> challengeRef =
        _challenges.doc(challengeId);

    return _db.runTransaction((transaction) async {
      DocumentSnapshot<Map<String, dynamic>> snapshot =
          await transaction.get(challengeRef);
      if (!snapshot.exists) {
        throw ChallengeException('This challenge no longer exists.');
      }

      Challenge challenge = Challenge.fromDoc(snapshot);
      if (challenge.hasSubmitted(uid)) {
        return;
      }
      if (challenge.isDeclined) {
        throw ChallengeException('This challenge was declined.');
      }

      String opponentUid = challenge.opponentUid(uid);
      Map<String, dynamic> challengeUpdates = {
        'scores.$uid': {
          'points': points,
          'correct': correct,
          'timeMs': timeMs,
          'submittedAt': FieldValue.serverTimestamp(),
        },
      };
      Map<String, dynamic> myResult = {
        'uid': uid,
        'challengeId': challengeId,
        'mode': 'challenge',
        'opponentUid': opponentUid,
        'opponentNickname': challenge.opponentNickname(uid),
        'category': challenge.category,
        'difficulty': challenge.difficulty,
        'points': points,
        'correct': correct,
        'totalQuestions': challenge.questions.length,
        'timeMs': timeMs,
        'bestStreak': bestStreak,
        'outcome': null,
        'createdAt': FieldValue.serverTimestamp(),
      };

      ChallengeScore? opponentScore = challenge.scores[opponentUid];
      if (opponentScore != null && !challenge.isCompleted) {
        String week = LeaderboardService.currentWeekKey();
        int? myWeeklyBest =
            await _leaderboard.readWeeklyBest(transaction, uid, week);
        int? opponentWeeklyBest =
            await _leaderboard.readWeeklyBest(transaction, opponentUid, week);

        ChallengeScore myScore =
            ChallengeScore(points: points, correct: correct, timeMs: timeMs);
        String? winnerUid =
            Challenge.pickWinner(uid, myScore, opponentUid, opponentScore);

        challengeUpdates['status'] = Challenge.completed;
        challengeUpdates['winnerUid'] = winnerUid;
        challengeUpdates['completedAt'] = FieldValue.serverTimestamp();
        myResult['outcome'] = Challenge.outcomeFor(uid, winnerUid);

        transaction.update(_resultRef(challengeId, opponentUid), {
          'outcome': Challenge.outcomeFor(opponentUid, winnerUid),
        });
        _leaderboard.addPoints(
          transaction,
          uid: uid,
          nickname: challenge.nicknameOf(uid),
          points: points,
          week: week,
          weeklyBest: myWeeklyBest,
        );
        _leaderboard.addPoints(
          transaction,
          uid: opponentUid,
          nickname: challenge.nicknameOf(opponentUid),
          points: opponentScore.points,
          week: week,
          weeklyBest: opponentWeeklyBest,
        );
      }

      transaction.set(_resultRef(challengeId, uid), myResult);
      transaction.update(challengeRef, challengeUpdates);
    });
  }
}
