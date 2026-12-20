import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/challenge.dart';
import 'package:quiz_arena/models/challenge_attempt.dart';
import 'package:quiz_arena/providers/challenge_game.dart';
import 'package:quiz_arena/providers/challenges_provider.dart';
import 'package:quiz_arena/services/challenge_service.dart';

import '../helpers/member3_fakes.dart';

/// Lets the streams and futures started by the provider finish.
Future<void> _settle() async {
  for (int i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

ChallengeAttempt _attempt(String challengeId, {String uid = 'bob'}) {
  return ChallengeAttempt(
    challengeId: challengeId,
    uid: uid,
    category: null,
    difficulty: null,
    points: 270,
    correct: 2,
    totalQuestions: 3,
    timeMs: 15000,
    bestStreak: 2,
    playedAt: DateTime(2026, 12, 14),
  );
}

void main() {
  late FakeChallengeService service;
  late FakeUserService users;
  late FakeQuestionSource questions;
  late MemoryAttemptStore store;
  late StreamController<List<ConnectivityResult>> connectivity;
  late List<ChallengesProvider> providers;

  setUp(() {
    service = FakeChallengeService();
    users = FakeUserService()
      ..addUser('alice', 'Alice')
      ..addUser('bob', 'Bob');
    questions = FakeQuestionSource();
    store = MemoryAttemptStore();
    connectivity = StreamController<List<ConnectivityResult>>.broadcast();
    providers = [];
  });

  tearDown(() {
    for (ChallengesProvider provider in providers) {
      provider.dispose();
    }
  });

  ChallengesProvider newProvider(String uid, {bool withStore = false}) {
    ChallengesProvider provider = ChallengesProvider(
      uid: uid,
      questionSource: questions,
      challengeService: service,
      userService: users,
      attemptStore: withStore ? store : null,
      connectivityChanges: connectivity.stream,
    );
    providers.add(provider);
    return provider;
  }

  Future<void> emit(List<Challenge> challenges) async {
    service.challenges.add(challenges);
    await _settle();
  }

  group('challenge lists', () {
    test('shows a spinner until the first list, then the challenges',
        () async {
      ChallengesProvider provider = newProvider('alice');
      expect(provider.challenges, isNull);

      await emit([makeChallenge()]);

      expect(provider.challenges, hasLength(1));
      expect(provider.hasError, isFalse);
    });

    test('a Firestore error shows the error message', () async {
      ChallengesProvider provider = newProvider('alice');

      service.challenges.addError(Exception('permission denied'));
      await _settle();

      expect(provider.hasError, isTrue);
    });

    test('sorts challenges into your turn, waiting and finished', () async {
      ChallengesProvider bob = newProvider('bob');

      await emit([
        makeChallenge(id: 'new'), // Bob has to accept or decline.
        makeChallenge(id: 'play', status: Challenge.accepted),
        makeChallenge(
          id: 'played',
          status: Challenge.accepted,
          scores: {'bob': score(200)},
        ),
        makeChallenge(id: 'won', status: Challenge.completed, winnerUid: 'bob'),
        makeChallenge(id: 'no', status: Challenge.declined),
      ]);

      expect(bob.yourTurn.map((c) => c.id), ['new', 'play']);
      expect(bob.waiting.map((c) => c.id), ['played']);
      expect(bob.finished.map((c) => c.id), ['won', 'no']);
    });

    test('the sender sees an unanswered challenge as waiting once played',
        () async {
      ChallengesProvider alice = newProvider('alice');

      await emit([
        makeChallenge(id: 'fresh'),
        makeChallenge(id: 'sent', scores: {'alice': score(300)}),
      ]);

      expect(alice.yourTurn.map((c) => c.id), ['fresh']);
      expect(alice.waiting.map((c) => c.id), ['sent']);
      expect(alice.statusText(alice.waiting.single), 'Waiting for Bob to accept');
    });

    test('the Sent / Received filter (sent and received challenges)',
        () async {
      ChallengesProvider bob = newProvider('bob');
      Challenge received = makeChallenge(id: 'received');
      Challenge sent = Challenge(
        id: 'sent',
        fromUid: 'bob',
        fromNickname: 'Bob',
        toUid: 'alice',
        toNickname: 'Alice',
        status: Challenge.pending,
        category: null,
        difficulty: null,
        questions: makeQuestions(3),
        scores: const {},
        winnerUid: null,
        createdAt: null,
      );
      await emit([received, sent]);

      expect(bob.yourTurn.map((c) => c.id), ['received', 'sent']);

      bob.setFilter(ChallengeFilter.sent);
      expect(bob.yourTurn.map((c) => c.id), ['sent']);

      bob.setFilter(ChallengeFilter.received);
      expect(bob.yourTurn.map((c) => c.id), ['received']);

      bob.setFilter(ChallengeFilter.all);
      expect(bob.yourTurn, hasLength(2));
    });

    test('findChallenge looks a challenge up by id', () async {
      ChallengesProvider bob = newProvider('bob');
      await emit([makeChallenge(id: 'x')]);

      expect(bob.findChallenge('x')!.id, 'x');
      expect(bob.findChallenge('nope'), isNull);
    });

    test('accept and decline go to the service with my uid', () async {
      ChallengesProvider bob = newProvider('bob');

      await bob.accept('c1');
      await bob.decline('c2');

      expect(service.accepted, ['c1']);
      expect(service.declined, ['c2']);
    });
  });

  group('one try per challenge', () {
    test('a challenge started somewhere else must be forfeited', () async {
      ChallengesProvider bob = newProvider('bob');
      Challenge left = makeChallenge(
        status: Challenge.accepted,
        startedBy: ['bob'],
      );
      await emit([left]);

      expect(bob.canPlay(left), isFalse);
      expect(bob.mustForfeit(left), isTrue);
      expect(bob.yourTurn.single.id, 'c1');

      await bob.sendForfeit(left);

      SubmittedScore sent = service.submitted.single;
      expect(sent.points, 0);
      expect(sent.correct, 0);
      expect(sent.timeMs, 3 * ChallengeGame.timeLimitSeconds * 1000);
    });

    test('no forfeit is needed for a challenge that can still be played',
        () async {
      ChallengesProvider bob = newProvider('bob');
      Challenge open = makeChallenge(status: Challenge.accepted);

      await bob.sendForfeit(open);

      expect(bob.mustForfeit(open), isFalse);
      expect(service.submitted, isEmpty);
    });

    test('a score saved on this phone blocks playing again', () async {
      await store.save(_attempt('c1'), makeQuestions(3), []);
      service.submitError = Exception('offline');
      ChallengesProvider bob = newProvider('bob', withStore: true);
      Challenge challenge = makeChallenge(
        status: Challenge.accepted,
        startedBy: ['bob'],
      );
      await emit([challenge]);

      expect(bob.hasPendingAttempt(challenge), isTrue);
      expect(bob.canPlay(challenge), isFalse);
      expect(bob.mustForfeit(challenge), isFalse);
      expect(bob.waiting.single.id, 'c1');
      expect(
        bob.statusText(challenge),
        'Score saved, it will be sent when you are online',
      );
    });
  });

  group('uploading scores saved offline', () {
    test('uploads saved scores on start-up', () async {
      await store.save(_attempt('c1'), makeQuestions(3), []);

      ChallengesProvider bob = newProvider('bob', withStore: true);
      await _settle();

      expect(service.submitted.single.challengeId, 'c1');
      expect(service.submitted.single.points, 270);
      expect(store.waiting, isEmpty);
      expect(bob.pendingIds, isEmpty);
    });

    test('keeps them while offline and sends them when the network returns',
        () async {
      await store.save(_attempt('c1'), makeQuestions(3), []);
      service.submitError = Exception('offline');

      ChallengesProvider bob = newProvider('bob', withStore: true);
      await _settle();
      expect(bob.pendingIds, {'c1'});
      expect(store.waiting, hasLength(1));

      // Still no connection: nothing happens.
      service.submitError = null;
      connectivity.add([ConnectivityResult.none]);
      await _settle();
      expect(service.submitted, isEmpty);

      // Wi-Fi is back.
      connectivity.add([ConnectivityResult.wifi]);
      await _settle();

      expect(service.submitted.single.challengeId, 'c1');
      expect(store.waiting, isEmpty);
      expect(bob.pendingIds, isEmpty);
    });

    test('a declined or deleted challenge is dropped from the queue',
        () async {
      await store.save(_attempt('c1'), makeQuestions(3), []);
      service.submitError = ChallengeException('This challenge was declined.');

      newProvider('bob', withStore: true);
      await _settle();

      expect(store.waiting, isEmpty);
    });

    test('skips the challenge being played right now', () async {
      ChallengesProvider bob = newProvider('bob', withStore: true);
      await _settle();
      Challenge challenge = makeChallenge(status: Challenge.accepted);
      ChallengeGame game = bob.createGame(challenge);
      game.start();
      await _settle();
      expect(store.waiting, hasLength(1));

      await bob.syncPending();

      expect(service.submitted, isEmpty);
      game.dispose();
    });

    test('closing an unfinished game uploads the score so far', () async {
      ChallengesProvider bob = newProvider('bob', withStore: true);
      await _settle();
      ChallengeGame game = bob.createGame(
        makeChallenge(status: Challenge.accepted),
      );
      game.start();
      await _settle();

      game.dispose();
      await _settle();

      expect(service.submitted.single.challengeId, 'c1');
      expect(service.submitted.single.points, 0);
      expect(store.waiting, isEmpty);
    });

    test('forgets a saved copy once Firestore has the score', () async {
      await store.save(_attempt('c1'), makeQuestions(3), []);
      service.submitError = Exception('offline');
      ChallengesProvider bob = newProvider('bob', withStore: true);
      await _settle();
      expect(bob.pendingIds, {'c1'});

      // The upload worked on an earlier run but the app closed before the
      // local row was cleared.
      await emit([
        makeChallenge(status: Challenge.accepted, scores: {'bob': score(270)}),
      ]);

      expect(bob.pendingIds, isEmpty);
      expect(store.removed, contains('c1'));
    });
  });

  group('sendChallenge', () {
    test('finds the friend by nickname and stores the questions', () async {
      ChallengesProvider alice = newProvider('alice');

      String id = await alice.sendChallenge(
        nickname: ' BOB ',
        category: '17',
        difficulty: 'hard',
        questionCount: 7,
      );

      expect(id, 'new-challenge');
      var (from, to, sentQuestions) = service.created.single;
      expect(from.uid, 'alice');
      expect(to.uid, 'bob');
      expect(sentQuestions, hasLength(7));
      expect(questions.lastAmount, 7);
      expect(questions.lastCategory, '17');
      expect(questions.lastDifficulty, 'hard');
    });

    test('an unknown nickname gives a clear error', () async {
      ChallengesProvider alice = newProvider('alice');

      expect(
        () => alice.sendChallenge(
          nickname: 'nobody',
          category: null,
          difficulty: null,
          questionCount: 5,
        ),
        throwsA(
          isA<ChallengeException>().having(
            (e) => e.message,
            'message',
            'No player is called "nobody".',
          ),
        ),
      );
    });

    test('you cannot challenge yourself', () async {
      ChallengesProvider alice = newProvider('alice');

      expect(
        () => alice.sendChallenge(
          nickname: 'alice',
          category: null,
          difficulty: null,
          questionCount: 5,
        ),
        throwsA(isA<ChallengeException>()),
      );
    });

    test('no questions for these settings gives a clear error', () async {
      questions.empty = true;
      ChallengesProvider alice = newProvider('alice');

      await expectLater(
        alice.sendChallenge(
          nickname: 'bob',
          category: null,
          difficulty: null,
          questionCount: 5,
        ),
        throwsA(isA<ChallengeException>()),
      );
      expect(service.created, isEmpty);
    });

    test('a missing profile gives a clear error', () async {
      users.users.remove('alice');
      ChallengesProvider alice = newProvider('alice');

      expect(
        () => alice.sendChallenge(
          nickname: 'bob',
          category: null,
          difficulty: null,
          questionCount: 5,
        ),
        throwsA(isA<ChallengeException>()),
      );
    });
  });
}
