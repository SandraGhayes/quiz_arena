import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/game_result.dart';
import 'leaderboard_service.dart';

/// Match history in Firestore (the results collection).
class ResultService {
  final FirebaseFirestore _db;
  final LeaderboardService _leaderboard;

  ResultService({FirebaseFirestore? db, LeaderboardService? leaderboard})
      : _db = db ?? FirebaseFirestore.instance,
        _leaderboard = leaderboard ?? LeaderboardService(db: db);

  String newGameId() => _db.collection('results').doc().id;

  /// Every result of [uid], newest first.
  Future<List<GameResult>> getMyResults(String uid) async {
    QuerySnapshot<Map<String, dynamic>> snapshot = await _db
        .collection('results')
        .where('uid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .get();
    return snapshot.docs.map((doc) => GameResult.fromDoc(doc)).toList();
  }

  /// Saves a solo game and adds its points to the leaderboards in one
  /// transaction. The result id is fixed ({gameId}_{uid}) and the
  /// transaction stops if it already exists, so an offline score that is
  /// uploaded twice only counts once.
  Future<void> saveSoloResult({
    required String gameId,
    required String uid,
    required String? category,
    required String? difficulty,
    required int points,
    required int correct,
    required int totalQuestions,
    required int timeMs,
    required int bestStreak,
    DateTime? playedAt,
  }) {
    DocumentReference<Map<String, dynamic>> resultRef =
        _db.collection('results').doc('${gameId}_$uid');
    DocumentReference<Map<String, dynamic>> userRef =
        _db.collection('users').doc(uid);
    String week = LeaderboardService.weekKey(playedAt ?? DateTime.now());

    return _db.runTransaction((transaction) async {
      DocumentSnapshot<Map<String, dynamic>> existing =
          await transaction.get(resultRef);
      if (existing.exists) {
        return;
      }
      DocumentSnapshot<Map<String, dynamic>> user =
          await transaction.get(userRef);
      String nickname = (user.data()?['nickname'] ?? 'Player') as String;
      int? weeklyBest =
          await _leaderboard.readWeeklyBest(transaction, uid, week);

      transaction.set(resultRef, {
        'uid': uid,
        'mode': GameResult.solo,
        'category': category,
        'difficulty': difficulty,
        'points': points,
        'correct': correct,
        'totalQuestions': totalQuestions,
        'timeMs': timeMs,
        'bestStreak': bestStreak,
        'outcome': null,
        'createdAt': FieldValue.serverTimestamp(),
      });
      _leaderboard.addPoints(
        transaction,
        uid: uid,
        nickname: nickname,
        points: points,
        week: week,
        weeklyBest: weeklyBest,
      );
    });
  }
}
