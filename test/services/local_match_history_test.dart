import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/challenge_attempt.dart';
import 'package:quiz_arena/models/game_result.dart';
import 'package:quiz_arena/models/solo_game_summary.dart';
import 'package:quiz_arena/services/challenge_attempt_store.dart';
import 'package:quiz_arena/services/local_match_history.dart';
import 'package:quiz_arena/services/pending_score_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/member3_fakes.dart';
import '../helpers/test_database.dart';

void main() {
  late Database db;
  late LocalMatchHistory history;
  late PendingScoreStore soloStore;
  late ChallengeAttemptStore challengeStore;

  setUp(() async {
    db = await openTestDatabase();
    history = LocalMatchHistory(() async => db);
    soloStore = PendingScoreStore(() async => db);
    challengeStore = ChallengeAttemptStore(() async => db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> addSolo(String id, DateTime playedAt, {String uid = 'bob'}) {
    return soloStore.add(
      SoloGameSummary(
        gameId: id,
        uid: uid,
        category: 'Art',
        difficulty: 'easy',
        points: 250,
        correct: 3,
        totalQuestions: 5,
        timeMs: 30000,
        bestStreak: 2,
        playedAt: playedAt,
      ),
    );
  }

  Future<void> addChallenge(String id, DateTime playedAt) {
    return challengeStore.save(
      ChallengeAttempt(
        challengeId: id,
        uid: 'bob',
        category: 'Science',
        difficulty: 'hard',
        points: 400,
        correct: 3,
        totalQuestions: 3,
        timeMs: 9000,
        bestStreak: 3,
        playedAt: playedAt,
      ),
      makeQuestions(3),
      [],
    );
  }

  test('returns my games newest first, with the Firestore result ids',
      () async {
    await addSolo('s1', DateTime(2026, 12, 1));
    await addChallenge('c1', DateTime(2026, 12, 5));
    await addSolo('s2', DateTime(2026, 12, 3));
    await addSolo('other', DateTime(2026, 12, 9), uid: 'alice');

    List<GameResult> games = await history.matches('bob');

    // Solo ids get the uid added, challenge ids already have it.
    expect(games.map((g) => g.id), ['c1_bob', 's2_bob', 's1_bob']);
    expect(games.first.isChallenge, isTrue);
    expect(games.first.points, 400);
    expect(games.first.createdAt, DateTime(2026, 12, 5));
    expect(games[1].mode, GameResult.solo);
    expect(games[1].category, 'Art');
  });

  test('marks games that still wait to be uploaded', () async {
    await addSolo('s1', DateTime(2026, 12, 1));
    await addChallenge('c1', DateTime(2026, 12, 5));
    await soloStore.remove('s1');

    List<GameResult> all = await history.matches('bob');
    expect(all.firstWhere((g) => g.id == 's1_bob').waitingToUpload, isFalse);
    expect(all.firstWhere((g) => g.id == 'c1_bob').waitingToUpload, isTrue);

    List<GameResult> waiting = await history.matches('bob', onlyWaiting: true);
    expect(waiting.map((g) => g.id), ['c1_bob']);
    expect(waiting.single.resultText, 'Challenge, waiting to upload');
  });

  test('resultIdFor matches the Firestore result document ids', () {
    expect(
      LocalMatchHistory.resultIdFor('game7', GameResult.solo, 'bob'),
      'game7_bob',
    );
    expect(
      LocalMatchHistory.resultIdFor('c1_bob', GameResult.challenge, 'bob'),
      'c1_bob',
    );
  });

  test('no games gives an empty list', () async {
    expect(await history.matches('bob'), isEmpty);
  });
}
