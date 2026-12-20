import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/app_notification.dart';
import 'package:quiz_arena/models/app_settings.dart';
import 'package:quiz_arena/models/challenge.dart';
import 'package:quiz_arena/services/notification_planner.dart';
import 'package:quiz_arena/services/streak_calculator.dart';

Challenge _challenge(
  String id, {
  String from = 'ann',
  String to = 'bob',
  String status = Challenge.pending,
  Map<String, ChallengeScore> scores = const {},
  String? winner,
  String? category,
}) {
  return Challenge(
    id: id,
    fromUid: from,
    fromNickname: from.toUpperCase(),
    toUid: to,
    toNickname: to.toUpperCase(),
    status: status,
    category: category,
    difficulty: null,
    questions: const [],
    scores: scores,
    winnerUid: winner,
    createdAt: null,
  );
}

final _score = ChallengeScore(points: 100, correct: 5, timeMs: 30000);

ChallengePlan _plan(
  List<Challenge> current, {
  List<Challenge>? previous,
  Set<String>? handled = const {},
  AppSettings settings = const AppSettings(),
  String uid = 'bob',
}) {
  return NotificationPlanner.planChallenges(
    uid: uid,
    previous: previous,
    current: current,
    handled: handled,
    settings: settings,
  );
}

void main() {
  group('a friend sends a challenge', () {
    test('a new pending challenge for me is announced', () {
      final plan = _plan([_challenge('c1')], previous: []);

      expect(plan.toShow, hasLength(1));
      expect(plan.toShow.single.title, 'New challenge');
      expect(plan.toShow.single.body, contains('ANN challenged you'));
      expect(plan.toShow.single.payload, 'challenge:c1');
    });

    test('says the category when there is one', () {
      final plan = _plan([_challenge('c1', category: 'Art')], previous: []);

      expect(plan.toShow.single.body, contains('(Art)'));
    });

    test('a challenge I sent is not announced to me', () {
      final plan = _plan([
        _challenge('c1', from: 'bob', to: 'ann'),
      ], previous: []);

      expect(plan.toShow, isEmpty);
    });

    test('one that is already accepted is not an invitation', () {
      final plan = _plan([
        _challenge('c1', status: Challenge.accepted),
      ], previous: []);

      expect(plan.toShow, isEmpty);
    });

    test('is not announced twice', () {
      final first = _plan([_challenge('c1')], previous: []);
      final second = _plan(
        [_challenge('c1')],
        previous: [_challenge('c1')],
        handled: first.handled,
      );

      expect(first.toShow, hasLength(1));
      expect(second.toShow, isEmpty);
    });

    test('two new ones give two notifications with different ids', () {
      final plan = _plan([_challenge('c1'), _challenge('c2')], previous: []);

      expect(plan.toShow, hasLength(2));
      expect(plan.toShow[0].id, isNot(plan.toShow[1].id));
    });

    test('is silent when the setting is off, and stays silent later', () {
      final off = _plan(
        [_challenge('c1')],
        previous: [],
        settings: const AppSettings(notifyChallenges: false),
      );
      final later = _plan(
        [_challenge('c1')],
        previous: [_challenge('c1')],
        handled: off.handled,
      );

      expect(off.toShow, isEmpty);
      expect(later.toShow, isEmpty);
    });
  });

  group('the first look at the challenges', () {
    test('never seen before: remembers them and shows nothing', () {
      final plan = _plan(
        [
          _challenge('c1'),
          _challenge(
            'c2',
            status: Challenge.completed,
            scores: {'bob': _score, 'ann': _score},
            winner: 'bob',
          ),
        ],
        previous: null,
        handled: null,
      );

      expect(plan.toShow, isEmpty);
      expect(plan.handled, containsAll(['invite:c1', 'result:c2']));
    });

    test('after a restart, a challenge that arrived meanwhile is shown', () {
      final seen = _plan([_challenge('c1')], previous: null, handled: null);

      final plan = _plan(
        [_challenge('c1'), _challenge('c2')],
        previous: null,
        handled: seen.handled,
      );

      expect(plan.toShow.map((n) => n.payload), ['challenge:c2']);
    });
  });

  group('a challenge result is ready', () {
    final waiting = _challenge(
      'c1',
      status: Challenge.accepted,
      scores: {'bob': _score},
    );

    Challenge finished(String? winner) => _challenge(
      'c1',
      status: Challenge.completed,
      scores: {'bob': _score, 'ann': _score},
      winner: winner,
    );

    test('announced when my friend finishes after me', () {
      final plan = _plan([finished('bob')], previous: [waiting]);

      expect(plan.toShow, hasLength(1));
      expect(plan.toShow.single.title, 'Challenge result is ready');
      expect(plan.toShow.single.body, 'You beat ANN!');
      expect(plan.toShow.single.payload, 'challenge:c1');
    });

    test('says when I lost', () {
      final plan = _plan([finished('ann')], previous: [waiting]);

      expect(plan.toShow.single.body, 'ANN won this time.');
    });

    test('says when it is a tie', () {
      final plan = _plan([finished(null)], previous: [waiting]);

      expect(plan.toShow.single.body, "It's a tie with ANN.");
    });

    test('also announced to the player who sent the challenge', () {
      final sent = _challenge(
        'c1',
        from: 'bob',
        to: 'ann',
        status: Challenge.accepted,
        scores: {'bob': _score},
      );
      final done = _challenge(
        'c1',
        from: 'bob',
        to: 'ann',
        status: Challenge.completed,
        scores: {'bob': _score, 'ann': _score},
        winner: 'ann',
      );

      final plan = _plan([done], previous: [sent]);

      expect(plan.toShow.single.body, 'ANN won this time.');
    });

    test('not announced when my own score finished it', () {
      final myTurn = _challenge(
        'c1',
        status: Challenge.accepted,
        scores: {'ann': _score},
      );

      final plan = _plan([finished('bob')], previous: [myTurn]);

      expect(plan.toShow, isEmpty);
    });

    test('is not announced twice', () {
      final first = _plan([finished('bob')], previous: [waiting]);
      final second = _plan(
        [finished('bob')],
        previous: [finished('bob')],
        handled: first.handled,
      );

      expect(second.toShow, isEmpty);
    });

    test('a challenge between two other players is ignored', () {
      final other = _challenge(
        'c9',
        from: 'x',
        to: 'y',
        status: Challenge.completed,
      );

      expect(_plan([other], previous: []).toShow, isEmpty);
    });

    test('is silent when the setting is off', () {
      final plan = _plan(
        [finished('bob')],
        previous: [waiting],
        settings: const AppSettings(notifyResults: false),
      );

      expect(plan.toShow, isEmpty);
    });

    test('the two kinds can be turned off one by one', () {
      final plan = _plan(
        [_challenge('c1'), finished('bob').copyId('c2')],
        previous: [waiting.copyId('c2')],
        settings: const AppSettings(notifyResults: false),
      );

      expect(plan.toShow.map((n) => n.title), ['New challenge']);
    });
  });

  group('the daily reminder', () {
    final noStreak = Streak.none;

    List<PlannedReminder> plan(
      DateTime now, {
      AppSettings settings = const AppSettings(streakReminder: false),
      bool done = false,
    }) {
      return NotificationPlanner.planReminders(
        now: now,
        settings: settings,
        streak: noStreak,
        dailyDone: done,
        dailyLabel: 'Books',
      );
    }

    test('is today at the chosen time when it is still ahead', () {
      final reminders = plan(DateTime(2026, 12, 20, 9));

      expect(reminders.single.at, DateTime(2026, 12, 20, 18));
      expect(reminders.single.notification.id, 1);
      expect(reminders.single.notification.payload, 'daily');
      expect(reminders.single.notification.body, contains('Books'));
    });

    test('is tomorrow when the time has passed', () {
      final reminders = plan(DateTime(2026, 12, 20, 19));

      expect(reminders.single.at, DateTime(2026, 12, 21, 18));
    });

    test('is tomorrow when the challenge is done', () {
      final reminders = plan(DateTime(2026, 12, 20, 9), done: true);

      expect(reminders.single.at, DateTime(2026, 12, 21, 18));
    });

    test('exactly at the time is tomorrow, not now', () {
      final reminders = plan(DateTime(2026, 12, 20, 18));

      expect(reminders.single.at, DateTime(2026, 12, 21, 18));
    });

    test('goes over the end of a month and a year', () {
      expect(
        plan(DateTime(2026, 12, 31, 19)).single.at,
        DateTime(2027, 1, 1, 18),
      );
      expect(
        plan(DateTime(2026, 2, 28, 19)).single.at,
        DateTime(2026, 3, 1, 18),
      );
    });

    test('a reminder just after midnight is today', () {
      final reminders = plan(
        DateTime(2026, 12, 20, 23, 30),
        settings: const AppSettings(streakReminder: false, reminderMinutes: 5),
      );

      expect(reminders.single.at, DateTime(2026, 12, 21, 0, 5));
    });

    test(
      'uses the hour and minutes of the chosen time (7:45 has passed at 9:00)',
      () {
        final reminders = plan(
          DateTime(2026, 12, 20, 9),
          settings: const AppSettings(
            streakReminder: false,
            reminderMinutes: 7 * 60 + 45,
          ),
        );

        expect(reminders.single.at, DateTime(2026, 12, 21, 7, 45));
      },
    );

    test('nothing when it is turned off', () {
      final reminders = plan(
        DateTime(2026, 12, 20, 9),
        settings: const AppSettings(
          dailyReminder: false,
          streakReminder: false,
        ),
      );

      expect(reminders, isEmpty);
    });
  });

  group('the streak reminder', () {
    List<PlannedReminder> plan(
      DateTime now,
      Streak streak, {
      AppSettings settings = const AppSettings(dailyReminder: false),
    }) {
      return NotificationPlanner.planReminders(
        now: now,
        settings: settings,
        streak: streak,
        dailyDone: false,
        dailyLabel: 'Any category',
      );
    }

    const alive = Streak(current: 4, best: 6, playedToday: false);
    const safe = Streak(current: 4, best: 6, playedToday: true);

    test('is tonight at 20:00 when nothing was played today', () {
      final reminders = plan(DateTime(2026, 12, 20, 10), alive);

      expect(reminders.single.at, DateTime(2026, 12, 20, 20));
      expect(reminders.single.notification.id, 2);
      expect(reminders.single.notification.payload, 'streak');
      expect(reminders.single.notification.body, contains('4-day'));
    });

    test('is too late after 20:00: nothing is planned', () {
      expect(plan(DateTime(2026, 12, 20, 20, 30), alive), isEmpty);
      expect(plan(DateTime(2026, 12, 20, 20), alive), isEmpty);
    });

    test('is tomorrow night when today was played', () {
      final reminders = plan(DateTime(2026, 12, 20, 10), safe);

      expect(reminders.single.at, DateTime(2026, 12, 21, 20));
    });

    test('nothing without a streak', () {
      expect(plan(DateTime(2026, 12, 20, 10), Streak.none), isEmpty);
    });

    test('nothing when it is turned off', () {
      final reminders = plan(
        DateTime(2026, 12, 20, 10),
        alive,
        settings: const AppSettings(
          dailyReminder: false,
          streakReminder: false,
        ),
      );

      expect(reminders, isEmpty);
    });

    test('both reminders can be planned together', () {
      final reminders = plan(
        DateTime(2026, 12, 20, 10),
        alive,
        settings: const AppSettings(),
      );

      expect(reminders.map((r) => r.notification.id), [1, 2]);
    });
  });

  group('NotificationTarget', () {
    test('reads the three payloads back', () {
      expect(
        NotificationTarget.parse('challenge:abc'),
        NotificationTarget.challenge('abc'),
      );
      expect(NotificationTarget.parse('daily'), NotificationTarget.daily);
      expect(NotificationTarget.parse('streak'), NotificationTarget.streak);
    });

    test('a payload survives a round trip', () {
      final target = NotificationTarget.challenge('x1');

      expect(NotificationTarget.parse(target.payload), target);
    });

    test('unknown or empty payloads are null', () {
      expect(NotificationTarget.parse(null), isNull);
      expect(NotificationTarget.parse(''), isNull);
      expect(NotificationTarget.parse('challenge:'), isNull);
      expect(NotificationTarget.parse('something else'), isNull);
    });
  });
}

extension on Challenge {
  Challenge copyId(String newId) => Challenge(
    id: newId,
    fromUid: fromUid,
    fromNickname: fromNickname,
    toUid: toUid,
    toNickname: toNickname,
    status: status,
    category: category,
    difficulty: difficulty,
    questions: questions,
    scores: scores,
    winnerUid: winnerUid,
    createdAt: createdAt,
  );
}
