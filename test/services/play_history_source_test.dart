import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/challenge_attempt.dart';
import 'package:quiz_arena/models/solo_game_summary.dart';
import 'package:quiz_arena/services/challenge_attempt_store.dart';
import 'package:quiz_arena/services/pending_score_store.dart';
import 'package:quiz_arena/services/play_history_source.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/member3_fakes.dart';
import '../helpers/test_database.dart';

void main() {
  late Database db;
  late LocalPlayHistorySource source;

  setUp(() async {
    db = await openTestDatabase();
    source = LocalPlayHistorySource(() async => db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> addSolo(String id, DateTime playedAt, String uid) {
    return PendingScoreStore(() async => db).add(
      SoloGameSummary(
        gameId: id,
        uid: uid,
        category: 'Art',
        difficulty: 'easy',
        points: 100,
        correct: 1,
        totalQuestions: 5,
        timeMs: 1000,
        bestStreak: 1,
        playedAt: playedAt,
      ),
    );
  }

  test('a player with no games has no play times', () async {
    expect(await source.playTimes('amy'), isEmpty);
  });

  test('returns the games of this player only, newest first', () async {
    await addSolo('s1', DateTime(2026, 12, 1, 10), 'amy');
    await addSolo('s2', DateTime(2026, 12, 3, 10), 'amy');
    await addSolo('s3', DateTime(2026, 12, 2, 10), 'bob');

    final times = await source.playTimes('amy');

    expect(times, [DateTime(2026, 12, 3, 10), DateTime(2026, 12, 1, 10)]);
  });

  test('friend challenge attempts count as games too', () async {
    await ChallengeAttemptStore(() async => db).save(
      ChallengeAttempt(
        challengeId: 'c1',
        uid: 'amy',
        category: 'Science',
        difficulty: 'hard',
        points: 400,
        correct: 3,
        totalQuestions: 3,
        timeMs: 9000,
        bestStreak: 3,
        playedAt: DateTime(2026, 12, 5, 9),
      ),
      makeQuestions(3),
      [],
    );

    expect(await source.playTimes('amy'), [DateTime(2026, 12, 5, 9)]);
  });

  test('NoPlayHistory returns no games', () async {
    expect(await const NoPlayHistory().playTimes('amy'), isEmpty);
  });
}
