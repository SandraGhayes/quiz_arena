import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/challenge.dart';
import 'package:quiz_arena/models/challenge_attempt.dart';
import 'package:quiz_arena/models/game_result.dart';

import '../helpers/member3_fakes.dart';

void main() {
  group('Challenge.pickWinner (challenge result comparison)', () {
    test('more points wins', () {
      expect(
        Challenge.pickWinner('alice', score(500), 'bob', score(300)),
        'alice',
      );
      expect(
        Challenge.pickWinner('alice', score(200), 'bob', score(300)),
        'bob',
      );
    });

    test('more points wins even when slower', () {
      String? winner = Challenge.pickWinner(
        'alice',
        score(500, timeMs: 90000),
        'bob',
        score(499, timeMs: 1000),
      );
      expect(winner, 'alice');
    });

    test('same points: the faster total time wins', () {
      String? winner = Challenge.pickWinner(
        'alice',
        score(400, timeMs: 30000),
        'bob',
        score(400, timeMs: 25000),
      );
      expect(winner, 'bob');
    });

    test('same points and same time is a tie (null)', () {
      String? winner = Challenge.pickWinner(
        'alice',
        score(400, timeMs: 30000),
        'bob',
        score(400, timeMs: 30000),
      );
      expect(winner, isNull);
    });
  });

  group('Challenge.outcomeFor', () {
    test('gives win, loss or tie from the winner uid', () {
      expect(Challenge.outcomeFor('alice', 'alice'), GameResult.win);
      expect(Challenge.outcomeFor('bob', 'alice'), GameResult.loss);
      expect(Challenge.outcomeFor('alice', null), GameResult.tie);
      expect(Challenge.outcomeFor('bob', null), GameResult.tie);
    });
  });

  group('who can play', () {
    test('the sender can play straight away, the friend only after accepting',
        () {
      Challenge pending = makeChallenge();
      expect(pending.canPlay('alice'), isTrue);
      expect(pending.canPlay('bob'), isFalse);
      expect(pending.canRespond('bob'), isTrue);
      expect(pending.canRespond('alice'), isFalse);

      Challenge accepted = makeChallenge(status: Challenge.accepted);
      expect(accepted.canPlay('alice'), isTrue);
      expect(accepted.canPlay('bob'), isTrue);
      expect(accepted.canRespond('bob'), isFalse);
    });

    test('nobody can play twice', () {
      Challenge challenge = makeChallenge(
        status: Challenge.accepted,
        scores: {'alice': score(300)},
      );
      expect(challenge.canPlay('alice'), isFalse);
      expect(challenge.canPlay('bob'), isTrue);
    });

    test('pressing Start on another phone blocks a second try', () {
      Challenge challenge = makeChallenge(
        status: Challenge.accepted,
        startedBy: ['bob'],
      );
      expect(challenge.canPlay('bob'), isFalse);
      expect(challenge.leftUnfinished('bob'), isTrue);
      expect(challenge.leftUnfinished('alice'), isFalse);
    });

    test('a started game with a score is not "left unfinished"', () {
      Challenge challenge = makeChallenge(
        status: Challenge.accepted,
        startedBy: ['bob'],
        scores: {'bob': score(100)},
      );
      expect(challenge.leftUnfinished('bob'), isFalse);
    });

    test('nobody can play a declined or completed challenge', () {
      Challenge declined = makeChallenge(status: Challenge.declined);
      expect(declined.canPlay('alice'), isFalse);
      expect(declined.canPlay('bob'), isFalse);
      expect(declined.canRespond('bob'), isFalse);

      Challenge completed = makeChallenge(status: Challenge.completed);
      expect(completed.canPlay('alice'), isFalse);
      expect(completed.canPlay('bob'), isFalse);
    });
  });

  group('helpers', () {
    test('opponent, nickname and direction', () {
      Challenge challenge = makeChallenge();
      expect(challenge.opponentUid('alice'), 'bob');
      expect(challenge.opponentUid('bob'), 'alice');
      expect(challenge.opponentNickname('alice'), 'Bob');
      expect(challenge.opponentNickname('bob'), 'Alice');
      expect(challenge.nicknameOf('alice'), 'Alice');
      expect(challenge.isSentBy('alice'), isTrue);
      expect(challenge.isSentBy('bob'), isFalse);
    });

    test('isTie only for a completed challenge without a winner', () {
      expect(makeChallenge(status: Challenge.completed).isTie, isTrue);
      expect(
        makeChallenge(status: Challenge.completed, winnerUid: 'bob').isTie,
        isFalse,
      );
      expect(makeChallenge(status: Challenge.accepted).isTie, isFalse);
    });
  });

  group('statusText', () {
    test('pending challenge', () {
      Challenge challenge = makeChallenge();
      expect(challenge.statusText('bob'), 'New challenge from Alice');
      expect(challenge.statusText('alice'), 'Your turn to play');
    });

    test('sender played, friend has not accepted yet', () {
      Challenge challenge = makeChallenge(scores: {'alice': score(300)});
      expect(challenge.statusText('alice'), 'Waiting for Bob to accept');
    });

    test('friend accepted, sender still waiting for them to play', () {
      Challenge challenge = makeChallenge(
        status: Challenge.accepted,
        scores: {'alice': score(300)},
      );
      expect(challenge.statusText('alice'), 'Waiting for Bob to play');
      expect(challenge.statusText('bob'), 'Your turn to play');
    });

    test('left without finishing', () {
      Challenge challenge = makeChallenge(
        status: Challenge.accepted,
        startedBy: ['bob'],
      );
      expect(
        challenge.statusText('bob'),
        'You left this challenge without finishing',
      );
    });

    test('finished: won, lost and tie', () {
      Challenge won = makeChallenge(
        status: Challenge.completed,
        winnerUid: 'alice',
      );
      expect(won.statusText('alice'), 'You won');
      expect(won.statusText('bob'), 'You lost');

      Challenge tie = makeChallenge(status: Challenge.completed);
      expect(tie.statusText('alice'), "It's a tie");
    });

    test('declined', () {
      Challenge challenge = makeChallenge(status: Challenge.declined);
      expect(challenge.statusText('bob'), 'You declined');
      expect(challenge.statusText('alice'), 'Bob declined');
    });
  });

  group('Challenge.fromMap', () {
    test('reads every field, the stored questions and the scores', () {
      Challenge challenge = Challenge.fromMap('abc', {
        'fromUid': 'alice',
        'fromNickname': 'Alice',
        'toUid': 'bob',
        'toNickname': 'Bob',
        'status': 'accepted',
        'category': 'Science',
        'difficulty': 'hard',
        'questions': [makeQuestion(1).toMap(), makeQuestion(2).toMap()],
        'scores': {
          'alice': {'points': 250, 'correct': 2, 'timeMs': 8000},
        },
        'winnerUid': null,
        'createdAt': Timestamp.fromDate(DateTime(2026, 12, 10, 9, 30)),
        'startedBy': ['alice'],
      });

      expect(challenge.id, 'abc');
      expect(challenge.fromUid, 'alice');
      expect(challenge.toNickname, 'Bob');
      expect(challenge.status, Challenge.accepted);
      expect(challenge.category, 'Science');
      expect(challenge.difficulty, 'hard');
      expect(challenge.questions, hasLength(2));
      expect(challenge.questions[1].text, 'Question 2');
      expect(challenge.questions[1].correctAnswer, 'right 2');
      expect(challenge.questions[1].answers, hasLength(4));
      expect(challenge.scores['alice']!.points, 250);
      expect(challenge.scores['alice']!.correct, 2);
      expect(challenge.scores['alice']!.timeMs, 8000);
      expect(challenge.hasSubmitted('alice'), isTrue);
      expect(challenge.hasSubmitted('bob'), isFalse);
      expect(challenge.createdAt, DateTime(2026, 12, 10, 9, 30));
      expect(challenge.startedBy, ['alice']);
    });

    test('missing fields fall back to safe defaults', () {
      Challenge challenge = Challenge.fromMap('empty', {});

      expect(challenge.status, Challenge.pending);
      expect(challenge.questions, isEmpty);
      expect(challenge.scores, isEmpty);
      expect(challenge.startedBy, isEmpty);
      expect(challenge.createdAt, isNull);
      expect(challenge.winnerUid, isNull);
    });

    test('a score without some numbers reads them as 0', () {
      ChallengeScore partial = ChallengeScore.fromMap({'points': 120});
      expect(partial.points, 120);
      expect(partial.correct, 0);
      expect(partial.timeMs, 0);
    });
  });

  group('ChallengeAttempt', () {
    test('uses the same id as the Firestore result document', () {
      ChallengeAttempt attempt = ChallengeAttempt(
        challengeId: 'c1',
        uid: 'bob',
        category: null,
        difficulty: null,
        points: 0,
        correct: 0,
        totalQuestions: 5,
        timeMs: 0,
        bestStreak: 0,
        playedAt: DateTime(2026),
      );
      expect(attempt.matchId, 'c1_bob');
      expect(ChallengeAttempt.matchIdFor('c1', 'bob'), 'c1_bob');
    });
  });
}
