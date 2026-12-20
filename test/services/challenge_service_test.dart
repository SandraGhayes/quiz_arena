import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/challenge.dart';
import 'package:quiz_arena/models/game_result.dart';
import 'package:quiz_arena/services/challenge_service.dart';
import 'package:quiz_arena/services/leaderboard_service.dart';
import 'package:quiz_arena/services/user_service.dart';

import '../helpers/member3_fakes.dart';

const UserProfile _alice = UserProfile(uid: 'alice', nickname: 'Alice');
const UserProfile _bob = UserProfile(uid: 'bob', nickname: 'Bob');

void main() {
  late FakeFirebaseFirestore db;
  late ChallengeService service;

  setUp(() async {
    db = FakeFirebaseFirestore();
    service = ChallengeService(db: db);
    await db.collection('users').doc('alice').set({
      'nickname': 'Alice',
      'totalPoints': 1000,
    });
    await db.collection('users').doc('bob').set({
      'nickname': 'Bob',
      'totalPoints': 0,
    });
  });

  Future<String> createChallenge({int questions = 3}) {
    return service.createChallenge(
      from: _alice,
      to: _bob,
      category: 'Science',
      difficulty: 'easy',
      questions: makeQuestions(questions),
    );
  }

  Future<Challenge> readChallenge(String id) async {
    return Challenge.fromDoc(await db.collection('challenges').doc(id).get());
  }

  Future<Map<String, dynamic>?> readResult(String id) async {
    return (await db.collection('results').doc(id).get()).data();
  }

  Future<int> totalPoints(String uid) async {
    return (await db.collection('users').doc(uid).get()).data()!['totalPoints']
        as int;
  }

  Future<int?> weeklyPoints(String uid) async {
    DocumentSnapshot<Map<String, dynamic>> entry = await db
        .collection('leaderboards')
        .doc(LeaderboardService.currentWeekKey())
        .collection('entries')
        .doc(uid)
        .get();
    return entry.data()?['points'] as int?;
  }

  Future<void> submit(
    String id,
    String uid,
    int points, {
    int correct = 2,
    int timeMs = 10000,
  }) {
    return service.submitScore(
      challengeId: id,
      uid: uid,
      points: points,
      correct: correct,
      timeMs: timeMs,
      bestStreak: correct,
    );
  }

  group('createChallenge', () {
    test('stores the exact question set so both players get the same one',
        () async {
      String id = await createChallenge(questions: 5);

      Challenge challenge = await readChallenge(id);
      expect(challenge.status, Challenge.pending);
      expect(challenge.fromUid, 'alice');
      expect(challenge.toNickname, 'Bob');
      expect(challenge.category, 'Science');
      expect(challenge.questions.map((q) => q.text), [
        for (int i = 1; i <= 5; i++) 'Question $i',
      ]);
      expect(challenge.questions.first.correctAnswer, 'right 1');
      expect(challenge.questions.first.incorrectAnswers, hasLength(3));
      expect(challenge.scores, isEmpty);

      Map<String, dynamic> raw =
          (await db.collection('challenges').doc(id).get()).data()!;
      expect(raw['players'], ['alice', 'bob']);
    });

    test('both players see the challenge in their list', () async {
      String id = await createChallenge();

      List<Challenge> forAlice = await service.watchMyChallenges('alice').first;
      List<Challenge> forBob = await service.watchMyChallenges('bob').first;
      List<Challenge> forCarl = await service.watchMyChallenges('carl').first;

      expect(forAlice.single.id, id);
      expect(forBob.single.id, id);
      expect(forCarl, isEmpty);
    });

    test('watchChallenge gives null for a deleted challenge', () async {
      expect(await service.watchChallenge('missing').first, isNull);

      String id = await createChallenge();
      Challenge? challenge = await service.watchChallenge(id).first;
      expect(challenge!.id, id);
    });
  });

  group('accept and decline', () {
    test('the friend can accept', () async {
      String id = await createChallenge();

      await service.accept(id, 'bob');

      expect((await readChallenge(id)).status, Challenge.accepted);
    });

    test('the sender cannot accept their own challenge', () async {
      String id = await createChallenge();

      await service.accept(id, 'alice');

      expect((await readChallenge(id)).status, Challenge.pending);
    });

    test('declining after the sender played marks their game "declined"',
        () async {
      String id = await createChallenge();
      await submit(id, 'alice', 300);

      await service.decline(id, 'bob');

      expect((await readChallenge(id)).status, Challenge.declined);
      expect((await readResult('${id}_alice'))!['outcome'], GameResult.declined);
      // A declined challenge gives nobody points.
      expect(await totalPoints('alice'), 1000);
    });

    test('a challenge that no longer exists gives a clear error', () async {
      expect(
        () => service.accept('missing', 'bob'),
        throwsA(isA<ChallengeException>()),
      );
    });
  });

  test('markStarted records who pressed Start', () async {
    String id = await createChallenge();

    await service.markStarted(id, 'alice');
    await service.markStarted(id, 'alice');

    Challenge challenge = await readChallenge(id);
    expect(challenge.startedBy, ['alice']);
    expect(challenge.canPlay('alice'), isFalse);
  });

  group('submitScore', () {
    test('the first score is saved with a fixed result id', () async {
      String id = await createChallenge();

      await submit(id, 'alice', 320, correct: 3, timeMs: 12000);

      Challenge challenge = await readChallenge(id);
      expect(challenge.scores['alice']!.points, 320);
      expect(challenge.scores['alice']!.timeMs, 12000);
      expect(challenge.status, Challenge.pending);

      Map<String, dynamic> result = (await readResult('${id}_alice'))!;
      expect(result['uid'], 'alice');
      expect(result['mode'], 'challenge');
      expect(result['opponentNickname'], 'Bob');
      expect(result['points'], 320);
      expect(result['totalQuestions'], 3);
      expect(result['outcome'], isNull);

      // Nothing goes on the leaderboard until both players have played.
      expect(await totalPoints('alice'), 1000);
      expect(await weeklyPoints('alice'), isNull);
    });

    test('a second score from the same player is ignored (counts once)',
        () async {
      String id = await createChallenge();
      await submit(id, 'alice', 320);

      await submit(id, 'alice', 999);

      expect((await readChallenge(id)).scores['alice']!.points, 320);
      expect((await readResult('${id}_alice'))!['points'], 320);
    });

    test('the second score finishes the challenge and picks the winner',
        () async {
      String id = await createChallenge();
      await submit(id, 'alice', 300);
      await service.accept(id, 'bob');

      await submit(id, 'bob', 450);

      Challenge challenge = await readChallenge(id);
      expect(challenge.status, Challenge.completed);
      expect(challenge.winnerUid, 'bob');
      expect((await readResult('${id}_bob'))!['outcome'], GameResult.win);
      expect((await readResult('${id}_alice'))!['outcome'], GameResult.loss);

      // Both players' points go on the leaderboards.
      expect(await totalPoints('alice'), 1300);
      expect(await totalPoints('bob'), 450);
      expect(await weeklyPoints('alice'), 300);
      expect(await weeklyPoints('bob'), 450);
    });

    test('equal points: the faster player wins', () async {
      String id = await createChallenge();
      await submit(id, 'alice', 300, timeMs: 15000);
      await service.accept(id, 'bob');

      await submit(id, 'bob', 300, timeMs: 9000);

      expect((await readChallenge(id)).winnerUid, 'bob');
    });

    test('equal points and time is a tie', () async {
      String id = await createChallenge();
      await submit(id, 'alice', 300, timeMs: 9000);
      await service.accept(id, 'bob');

      await submit(id, 'bob', 300, timeMs: 9000);

      Challenge challenge = await readChallenge(id);
      expect(challenge.isTie, isTrue);
      expect((await readResult('${id}_alice'))!['outcome'], GameResult.tie);
      expect((await readResult('${id}_bob'))!['outcome'], GameResult.tie);
    });

    test('retrying after the challenge is completed adds no points', () async {
      String id = await createChallenge();
      await submit(id, 'alice', 300);
      await service.accept(id, 'bob');
      await submit(id, 'bob', 450);

      // Lost connection, the app retries both uploads.
      await submit(id, 'bob', 450);
      await submit(id, 'alice', 300);

      expect(await totalPoints('alice'), 1300);
      expect(await totalPoints('bob'), 450);
      expect((await readChallenge(id)).winnerUid, 'bob');
    });

    test('the weekly board keeps the best game, not the sum', () async {
      String first = await createChallenge();
      await submit(first, 'alice', 500);
      await service.accept(first, 'bob');
      await submit(first, 'bob', 100);

      String second = await createChallenge();
      await submit(second, 'alice', 200);
      await service.accept(second, 'bob');
      await submit(second, 'bob', 300);

      expect(await weeklyPoints('alice'), 500);
      expect(await weeklyPoints('bob'), 300);
      expect(await totalPoints('alice'), 1700);
      expect(await totalPoints('bob'), 400);
    });

    test('a declined challenge refuses the score', () async {
      String id = await createChallenge();
      await service.decline(id, 'bob');

      expect(
        () => submit(id, 'alice', 300),
        throwsA(isA<ChallengeException>()),
      );
    });

    test('a deleted challenge refuses the score', () async {
      expect(
        () => submit('missing', 'alice', 300),
        throwsA(isA<ChallengeException>()),
      );
    });
  });
}
