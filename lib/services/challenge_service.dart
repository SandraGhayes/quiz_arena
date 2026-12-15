import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/challenge.dart';
import '../models/question.dart';
import 'leaderboard_service.dart';
import 'score_calculator.dart';
import 'user_service.dart';

class ChallengeException implements Exception {
  final String message;

  ChallengeException(this.message);

  @override
  String toString() => message;
}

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
      'scores': {},
      'winnerUid': null,
      'createdAt': FieldValue.serverTimestamp(),
      'completedAt': null,
    });
    return ref.id;
  }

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
    });
  }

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
        int comparison = ScoreCalculator.compareResults(
          points,
          timeMs,
          opponentScore.points,
          opponentScore.timeMs,
        );

        String? winnerUid;
        String myOutcome = 'tie';
        String opponentOutcome = 'tie';
        if (comparison < 0) {
          winnerUid = uid;
          myOutcome = 'win';
          opponentOutcome = 'loss';
        } else if (comparison > 0) {
          winnerUid = opponentUid;
          myOutcome = 'loss';
          opponentOutcome = 'win';
        }

        challengeUpdates['status'] = Challenge.completed;
        challengeUpdates['winnerUid'] = winnerUid;
        challengeUpdates['completedAt'] = FieldValue.serverTimestamp();
        myResult['outcome'] = myOutcome;

        transaction.update(_resultRef(challengeId, opponentUid), {
          'outcome': opponentOutcome,
        });
        _leaderboard.addPoints(
          transaction,
          uid,
          challenge.nicknameOf(uid),
          points,
        );
        _leaderboard.addPoints(
          transaction,
          opponentUid,
          challenge.nicknameOf(opponentUid),
          opponentScore.points,
        );
      }

      transaction.set(_resultRef(challengeId, uid), myResult);
      transaction.update(challengeRef, challengeUpdates);
    });
  }
}
