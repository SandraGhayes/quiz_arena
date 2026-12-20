import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/leaderboard.dart';

/// Global and weekly leaderboards.
///
/// Global: users/{uid}.totalPoints, the sum of every game.
/// Weekly: leaderboards/{week}/entries/{uid}, the best single game of that
/// week. A new week has no entries, so it starts empty by itself.
class LeaderboardService {
  static const int topCount = 50;

  final FirebaseFirestore _db;

  LeaderboardService({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  /// ISO week of [date], for example 2026-W51.
  static String weekKey(DateTime date) {
    DateTime day = DateTime.utc(date.year, date.month, date.day);
    DateTime thursday = day.add(Duration(days: 4 - day.weekday));
    DateTime firstOfYear = DateTime.utc(thursday.year, 1, 1);
    int week = thursday.difference(firstOfYear).inDays ~/ 7 + 1;
    return '${thursday.year}-W${week.toString().padLeft(2, '0')}';
  }

  static String currentWeekKey() => weekKey(DateTime.now());

  CollectionReference<Map<String, dynamic>> _weekEntries(String week) {
    return _db.collection('leaderboards').doc(week).collection('entries');
  }

  /// The weekly board keeps each player's best single game of the week.
  /// Returns true when [points] should replace the saved best.
  static bool isNewWeeklyBest(int points, int? savedBest) {
    return savedBest == null || points > savedBest;
  }

  /// Reads the player's best score for [week], or null if they have no
  /// entry yet. A Firestore transaction must do all its reads before its
  /// first write, so callers read this first and then call [addPoints].
  Future<int?> readWeeklyBest(
    Transaction transaction,
    String uid,
    String week,
  ) async {
    DocumentSnapshot<Map<String, dynamic>> entry =
        await transaction.get(_weekEntries(week).doc(uid));
    if (!entry.exists) {
      return null;
    }
    return (entry.data()?['points'] ?? 0) as int;
  }

  /// Adds [points] to the all-time total and, if it beats [weeklyBest],
  /// saves it as the player's best game of [week]. Always runs inside the
  /// transaction that saves the result, so a result can't count twice.
  void addPoints(
    Transaction transaction, {
    required String uid,
    required String nickname,
    required int points,
    required String week,
    required int? weeklyBest,
  }) {
    transaction.update(_db.collection('users').doc(uid), {
      'totalPoints': FieldValue.increment(points),
    });
    if (isNewWeeklyBest(points, weeklyBest)) {
      transaction.set(_weekEntries(week).doc(uid), {
        'nickname': nickname,
        'points': points,
      });
    }
  }

  /// Top players by total points. The player's rank is the number of
  /// players with more points, plus one.
  Future<Leaderboard> getGlobal(String uid) async {
    QuerySnapshot<Map<String, dynamic>> top = await _db
        .collection('users')
        .orderBy('totalPoints', descending: true)
        .limit(topCount)
        .get();

    DocumentSnapshot<Map<String, dynamic>> me =
        await _db.collection('users').doc(uid).get();
    if (!me.exists) {
      return Leaderboard(
        entries: _toEntries(top, 'totalPoints'),
        myPoints: 0,
        myRank: null,
      );
    }
    int myPoints = (me.data()?['totalPoints'] ?? 0) as int;

    AggregateQuerySnapshot higher = await _db
        .collection('users')
        .where('totalPoints', isGreaterThan: myPoints)
        .count()
        .get();

    return Leaderboard(
      entries: _toEntries(top, 'totalPoints'),
      myPoints: myPoints,
      myRank: (higher.count ?? 0) + 1,
    );
  }

  /// Top players by their best game this week.
  Future<Leaderboard> getWeekly(String uid) async {
    CollectionReference<Map<String, dynamic>> entries =
        _weekEntries(currentWeekKey());

    QuerySnapshot<Map<String, dynamic>> top = await entries
        .orderBy('points', descending: true)
        .limit(topCount)
        .get();

    DocumentSnapshot<Map<String, dynamic>> me = await entries.doc(uid).get();
    if (!me.exists) {
      return Leaderboard(
        entries: _toEntries(top, 'points'),
        myPoints: 0,
        myRank: null,
      );
    }
    int myPoints = (me.data()?['points'] ?? 0) as int;

    AggregateQuerySnapshot higher = await entries
        .where('points', isGreaterThan: myPoints)
        .count()
        .get();

    return Leaderboard(
      entries: _toEntries(top, 'points'),
      myPoints: myPoints,
      myRank: (higher.count ?? 0) + 1,
    );
  }

  List<LeaderboardEntry> _toEntries(
    QuerySnapshot<Map<String, dynamic>> snapshot,
    String pointsField,
  ) {
    List<LeaderboardEntry> entries = [];
    for (QueryDocumentSnapshot<Map<String, dynamic>> doc in snapshot.docs) {
      entries.add(LeaderboardEntry(
        uid: doc.id,
        nickname: (doc.data()['nickname'] ?? 'Player') as String,
        points: (doc.data()[pointsField] ?? 0) as int,
      ));
    }
    return entries;
  }
}
