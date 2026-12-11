import 'package:cloud_firestore/cloud_firestore.dart';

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

class LeaderboardService {
  static const int topCount = 50;

  final FirebaseFirestore _db = FirebaseFirestore.instance;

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

  void addPoints(
    Transaction transaction,
    String uid,
    String nickname,
    int points,
  ) {
    transaction.update(_db.collection('users').doc(uid), {
      'totalPoints': FieldValue.increment(points),
    });
    transaction.set(
      _weekEntries(currentWeekKey()).doc(uid),
      {
        'nickname': nickname,
        'points': FieldValue.increment(points),
      },
      SetOptions(merge: true),
    );
  }

  Future<Leaderboard> getGlobal(String uid) async {
    QuerySnapshot<Map<String, dynamic>> top = await _db
        .collection('users')
        .orderBy('totalPoints', descending: true)
        .limit(topCount)
        .get();

    DocumentSnapshot<Map<String, dynamic>> me =
        await _db.collection('users').doc(uid).get();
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
