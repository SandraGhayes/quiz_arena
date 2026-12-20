import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/leaderboard.dart';
import 'package:quiz_arena/services/leaderboard_service.dart';

void main() {
  group('weekKey (ISO weeks)', () {
    test('a normal week', () {
      expect(LeaderboardService.weekKey(DateTime(2026, 12, 15)), '2026-W51');
    });

    test('Monday to Sunday are the same week', () {
      expect(LeaderboardService.weekKey(DateTime(2026, 12, 14)), '2026-W51');
      expect(LeaderboardService.weekKey(DateTime(2026, 12, 20)), '2026-W51');
      expect(LeaderboardService.weekKey(DateTime(2026, 12, 21)), '2026-W52');
    });

    test('1 January 2026 (a Thursday) is week 1 of 2026', () {
      expect(LeaderboardService.weekKey(DateTime(2026, 1, 1)), '2026-W01');
    });

    test('31 December 2026 (a Thursday) is week 53 of 2026', () {
      expect(LeaderboardService.weekKey(DateTime(2026, 12, 31)), '2026-W53');
    });

    test('early January can belong to the last week of the year before', () {
      // 1 January 2027 is a Friday, so it is still in 2026-W53.
      expect(LeaderboardService.weekKey(DateTime(2027, 1, 1)), '2026-W53');
      expect(LeaderboardService.weekKey(DateTime(2027, 1, 4)), '2027-W01');
    });

    test('late December can belong to week 1 of the next year', () {
      // 29 December 2025 is a Monday; that week's Thursday is 1 Jan 2026.
      expect(LeaderboardService.weekKey(DateTime(2025, 12, 29)), '2026-W01');
    });

    test('the time of day does not matter', () {
      expect(
        LeaderboardService.weekKey(DateTime(2026, 12, 20, 23, 59)),
        LeaderboardService.weekKey(DateTime(2026, 12, 14, 0, 1)),
      );
    });
  });

  group('isNewWeeklyBest', () {
    test('the first game of the week is always the best', () {
      expect(LeaderboardService.isNewWeeklyBest(0, null), isTrue);
    });

    test('only a higher score replaces the saved best', () {
      expect(LeaderboardService.isNewWeeklyBest(500, 400), isTrue);
      expect(LeaderboardService.isNewWeeklyBest(400, 400), isFalse);
      expect(LeaderboardService.isNewWeeklyBest(300, 400), isFalse);
    });
  });

  group('reading the leaderboards', () {
    late FakeFirebaseFirestore db;
    late LeaderboardService service;
    String week = LeaderboardService.currentWeekKey();

    setUp(() async {
      db = FakeFirebaseFirestore();
      service = LeaderboardService(db: db);
      Map<String, int> totals = {'a': 900, 'b': 700, 'c': 700, 'd': 100};
      for (MapEntry<String, int> user in totals.entries) {
        await db.collection('users').doc(user.key).set({
          'nickname': 'Player ${user.key}',
          'totalPoints': user.value,
        });
      }
      Map<String, int> weekly = {'b': 400, 'd': 650};
      for (MapEntry<String, int> entry in weekly.entries) {
        await db
            .collection('leaderboards')
            .doc(week)
            .collection('entries')
            .doc(entry.key)
            .set({'nickname': 'Player ${entry.key}', 'points': entry.value});
      }
    });

    test('global: highest total first, with my rank', () async {
      Leaderboard board = await service.getGlobal('c');

      expect(board.entries.map((e) => e.points), [900, 700, 700, 100]);
      expect(board.entries.first.nickname, 'Player a');
      expect(board.myPoints, 700);
      // One player has more points, so "c" is rank 2 (shared with "b").
      expect(board.myRank, 2);
    });

    test('global: the last player is ranked after everyone else', () async {
      Leaderboard board = await service.getGlobal('d');
      expect(board.myRank, 4);
    });

    test('global: a player without a profile has no rank', () async {
      Leaderboard board = await service.getGlobal('nobody');
      expect(board.myRank, isNull);
      expect(board.myPoints, 0);
      expect(board.entries, hasLength(4));
    });

    test('weekly: best game this week, with my rank', () async {
      Leaderboard board = await service.getWeekly('b');

      expect(board.entries.map((e) => e.uid), ['d', 'b']);
      expect(board.myPoints, 400);
      expect(board.myRank, 2);
    });

    test('weekly: no game this week means no rank', () async {
      Leaderboard board = await service.getWeekly('a');
      expect(board.myRank, isNull);
      expect(board.myPoints, 0);
    });

    test('weekly: a new week starts empty', () async {
      await db.collection('leaderboards').doc(week).collection('entries').get()
          .then((snapshot) async {
        for (var doc in snapshot.docs) {
          await doc.reference.delete();
        }
      });

      Leaderboard board = await service.getWeekly('a');
      expect(board.entries, isEmpty);
    });

    test('only the top 50 players are listed', () async {
      for (int i = 0; i < 60; i++) {
        await db.collection('users').doc('extra$i').set({
          'nickname': 'Extra $i',
          'totalPoints': 1000 + i,
        });
      }

      Leaderboard board = await service.getGlobal('d');

      expect(board.entries, hasLength(LeaderboardService.topCount));
      expect(board.entries.first.points, 1059);
      expect(board.myRank, 64);
    });
  });

  group('addPoints inside a transaction', () {
    test('adds to the total and keeps the weekly best', () async {
      FakeFirebaseFirestore db = FakeFirebaseFirestore();
      LeaderboardService service = LeaderboardService(db: db);
      await db.collection('users').doc('a').set({'totalPoints': 100});

      Future<void> play(int points) {
        return db.runTransaction((transaction) async {
          int? best = await service.readWeeklyBest(transaction, 'a', '2026-W51');
          service.addPoints(
            transaction,
            uid: 'a',
            nickname: 'Ann',
            points: points,
            week: '2026-W51',
            weeklyBest: best,
          );
        });
      }

      await play(300);
      await play(200);
      await play(450);

      var user = await db.collection('users').doc('a').get();
      var entry = await db
          .collection('leaderboards')
          .doc('2026-W51')
          .collection('entries')
          .doc('a')
          .get();
      expect(user.data()!['totalPoints'], 1050);
      expect(entry.data(), {'nickname': 'Ann', 'points': 450});
    });
  });
}
