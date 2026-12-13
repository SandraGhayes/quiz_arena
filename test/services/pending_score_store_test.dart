import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/solo_game_summary.dart';
import 'package:quiz_arena/services/pending_score_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fake_solo_result_saver.dart';
import '../helpers/test_database.dart';

void main() {
  late Database db;
  late PendingScoreStore store;

  setUp(() async {
    db = await openTestDatabase();
    store = PendingScoreStore(() async => db);
  });

  tearDown(() async {
    await db.close();
  });

  test('saves the game, its player and a pending upload', () async {
    await store.add(makeSummary('g1'));

    expect(await db.query('players'), hasLength(1));
    List<Map<String, Object?>> matches = await db.query('matches');
    expect(matches.single['id'], 'g1');
    expect(matches.single['mode'], 'solo');
    expect(matches.single['points'], 420);
    expect(await store.count(), 1);
  });

  test('queues the same game only once', () async {
    await store.add(makeSummary('g1'));
    await store.add(makeSummary('g1'));

    expect(await store.count(), 1);
    expect(await db.query('matches'), hasLength(1));
  });

  test('returns pending games with all their fields, oldest first', () async {
    await store.add(makeSummary('g1'));
    await store.add(makeSummary('g2', uid: 'user-2'));

    List<SoloGameSummary> pending = await store.pending();

    expect(pending.map((s) => s.gameId), ['g1', 'g2']);
    expect(pending[1].uid, 'user-2');
    expect(pending[0].category, 'Science');
    expect(pending[0].difficulty, 'easy');
    expect(pending[0].correct, 4);
    expect(pending[0].totalQuestions, 5);
    expect(pending[0].timeMs, 31000);
    expect(pending[0].bestStreak, 3);
  });

  test('removing an upload keeps the game in history', () async {
    await store.add(makeSummary('g1'));

    await store.remove('g1');

    expect(await store.count(), 0);
    expect(await db.query('matches'), hasLength(1));
  });

  test('records failed attempts and the last error', () async {
    await store.add(makeSummary('g1'));

    await store.recordFailure('g1', Exception('timeout'));
    await store.recordFailure('g1', Exception('offline'));

    Map<String, Object?> row = (await db.query('pending_scores')).single;
    expect(row['attempts'], 2);
    expect(row['last_error'], contains('offline'));
  });
}
