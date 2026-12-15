import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/challenge_attempt.dart';
import 'package:quiz_arena/models/player.dart';
import 'package:quiz_arena/models/solo_game_summary.dart';
import 'package:quiz_arena/services/challenge_attempt_store.dart';
import 'package:quiz_arena/services/pending_score_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/member3_fakes.dart';
import '../helpers/test_database.dart';

ChallengeAttempt _attempt({
  String challengeId = 'c1',
  String uid = 'bob',
  int points = 150,
  int correct = 1,
  DateTime? playedAt,
}) {
  return ChallengeAttempt(
    challengeId: challengeId,
    uid: uid,
    category: 'Science',
    difficulty: 'easy',
    points: points,
    correct: correct,
    totalQuestions: 3,
    timeMs: 45000,
    bestStreak: correct,
    playedAt: playedAt ?? DateTime(2026, 12, 14, 20, 15),
  );
}

PlayerAnswer _answer(String? answer, bool correct, int points) {
  return PlayerAnswer(
    answer: answer,
    isCorrect: correct,
    points: points,
    timeMs: 3000,
  );
}

void main() {
  late Database db;
  late ChallengeAttemptStore store;

  setUp(() async {
    db = await openTestDatabase();
    store = ChallengeAttemptStore(() async => db);
  });

  tearDown(() async {
    await db.close();
  });

  test('saves the attempt as a challenge match with its answers', () async {
    await store.save(_attempt(), makeQuestions(3), [
      _answer(rightAnswer(1), true, 150),
    ]);

    Map<String, Object?> match = (await db.query('matches')).single;
    expect(match['id'], 'c1_bob');
    expect(match['mode'], 'challenge');
    expect(match['player_uid'], 'bob');
    expect(match['points'], 150);
    expect(match['total_questions'], 3);

    Map<String, Object?> answer = (await db.query('match_answers')).single;
    expect(answer['question_text'], 'Question 1');
    expect(answer['chosen_answer'], 'right 1');
    expect(answer['correct_answer'], 'right 1');
    expect(answer['is_correct'], 1);
    expect(answer['time_ms'], 3000);

    expect((await db.query('pending_scores')).single['match_id'], 'c1_bob');
  });

  test('saving again updates the same match instead of adding one', () async {
    List<PlayerAnswer> answers = [_answer(rightAnswer(1), true, 150)];
    await store.save(_attempt(points: 150), makeQuestions(3), answers);

    answers.add(_answer(null, false, 0));
    await store.save(_attempt(points: 150), makeQuestions(3), answers);

    answers.add(_answer(rightAnswer(3), true, 140));
    await store.save(
      _attempt(points: 290, correct: 2),
      makeQuestions(3),
      answers,
    );

    expect(await db.query('matches'), hasLength(1));
    expect((await db.query('matches')).single['points'], 290);
    expect(await db.query('pending_scores'), hasLength(1));

    List<Map<String, Object?>> saved =
        await db.query('match_answers', orderBy: 'question_index');
    expect(saved, hasLength(3));
    expect(saved[1]['chosen_answer'], isNull);
    expect(saved[1]['is_correct'], 0);
  });

  test('pending() returns the attempts of that player only', () async {
    await store.save(_attempt(challengeId: 'c1'), makeQuestions(3), []);
    await store.save(_attempt(challengeId: 'c2'), makeQuestions(3), []);
    await store.save(
      _attempt(challengeId: 'c3', uid: 'alice'),
      makeQuestions(3),
      [],
    );

    List<ChallengeAttempt> bobs = await store.pending('bob');

    expect(bobs.map((a) => a.challengeId), ['c1', 'c2']);
    expect(bobs.first.uid, 'bob');
    expect(bobs.first.points, 150);
    expect(bobs.first.category, 'Science');
    expect(bobs.first.timeMs, 45000);
    expect(bobs.first.playedAt, DateTime(2026, 12, 14, 20, 15));
    expect(await store.pendingChallengeIds('alice'), {'c3'});
  });

  test('a challenge id with underscores is read back correctly', () async {
    await store.save(
      _attempt(challengeId: 'abc_def_1', uid: 'user_2'),
      makeQuestions(3),
      [],
    );

    expect(await store.pendingChallengeIds('user_2'), {'abc_def_1'});
  });

  test('remove() clears the upload but keeps the match for history', () async {
    await store.save(_attempt(), makeQuestions(3), [
      _answer(rightAnswer(1), true, 150),
    ]);

    await store.remove('c1', 'bob');

    expect(await store.pending('bob'), isEmpty);
    expect(await db.query('matches'), hasLength(1));
    expect(await db.query('match_answers'), hasLength(1));
  });

  test('the solo upload queue ignores challenge attempts', () async {
    PendingScoreStore soloStore = PendingScoreStore(() async => db);
    await store.save(_attempt(), makeQuestions(3), []);
    await soloStore.add(
      SoloGameSummary(
        gameId: 'solo1',
        uid: 'bob',
        category: null,
        difficulty: null,
        points: 200,
        correct: 2,
        totalQuestions: 5,
        timeMs: 20000,
        bestStreak: 2,
        playedAt: DateTime(2026, 12, 10, 8),
      ),
    );

    List<SoloGameSummary> solo = await soloStore.pending();
    expect(solo.single.gameId, 'solo1');
    expect(solo.single.playedAt, DateTime(2026, 12, 10, 8));

    // And the challenge queue ignores solo games.
    expect((await store.pending('bob')).single.challengeId, 'c1');
  });
}
