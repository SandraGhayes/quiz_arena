import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/game_result.dart';
import 'package:quiz_arena/services/leaderboard_service.dart';
import 'package:quiz_arena/services/result_service.dart';

void main() {
  late FakeFirebaseFirestore db;
  late ResultService service;

  setUp(() async {
    db = FakeFirebaseFirestore();
    service = ResultService(db: db);
    await db.collection('users').doc('alice').set({
      'nickname': 'Alice',
      'totalPoints': 0,
    });
  });

  Future<void> saveSolo(String gameId, int points, {DateTime? playedAt}) {
    return service.saveSoloResult(
      gameId: gameId,
      uid: 'alice',
      category: 'Science',
      difficulty: 'easy',
      points: points,
      correct: 4,
      totalQuestions: 5,
      timeMs: 30000,
      bestStreak: 3,
      playedAt: playedAt,
    );
  }

  Future<int> totalPoints() async {
    return (await db.collection('users').doc('alice').get())
        .data()!['totalPoints'] as int;
  }

  Future<int?> weeklyPoints(String week) async {
    var entry = await db
        .collection('leaderboards')
        .doc(week)
        .collection('entries')
        .doc('alice')
        .get();
    return entry.data()?['points'] as int?;
  }

  test('saves a solo game and adds it to both leaderboards', () async {
    await saveSolo('g1', 420);

    var result = await db.collection('results').doc('g1_alice').get();
    expect(result.data()!['mode'], GameResult.solo);
    expect(result.data()!['points'], 420);
    expect(result.data()!['uid'], 'alice');
    expect(await totalPoints(), 420);
    expect(await weeklyPoints(LeaderboardService.currentWeekKey()), 420);
  });

  test('an upload retried after a lost connection only counts once',
      () async {
    await saveSolo('g1', 420);
    await saveSolo('g1', 420);
    await saveSolo('g1', 420);

    expect(await totalPoints(), 420);
    var results = await db.collection('results').get();
    expect(results.docs, hasLength(1));
  });

  test('a score uploaded late counts for the week it was played', () async {
    DateTime lastWeek = DateTime(2026, 12, 8);

    await saveSolo('old', 300, playedAt: lastWeek);

    expect(await weeklyPoints('2026-W50'), 300);
    expect(await weeklyPoints(LeaderboardService.currentWeekKey()), isNull);
    expect(await totalPoints(), 300);
  });

  test('the weekly entry keeps the higher of two games', () async {
    await saveSolo('low', 200);
    await saveSolo('high', 500);
    await saveSolo('middle', 300);

    expect(await weeklyPoints(LeaderboardService.currentWeekKey()), 500);
    expect(await totalPoints(), 1000);
  });

  test('getMyResults returns only my games, newest first', () async {
    await saveSolo('g1', 100);
    await Future.delayed(const Duration(milliseconds: 5));
    await saveSolo('g2', 200);
    await db.collection('results').doc('other').set({
      'uid': 'bob',
      'mode': 'solo',
      'points': 50,
      'createdAt': DateTime.now(),
    });

    List<GameResult> results = await service.getMyResults('alice');

    expect(results.map((r) => r.id), ['g2_alice', 'g1_alice']);
  });

  test('newGameId gives a new id every time', () {
    expect(service.newGameId(), isNot(service.newGameId()));
  });
}
