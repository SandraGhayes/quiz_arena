import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/app_notification.dart';
import 'package:quiz_arena/models/challenge.dart';
import 'package:quiz_arena/models/trivia_category.dart';
import 'package:quiz_arena/providers/home_provider.dart';
import 'package:quiz_arena/providers/notification_coordinator.dart';
import 'package:quiz_arena/providers/settings_provider.dart';

import '../helpers/home_fakes.dart';
import '../helpers/memory_settings_store.dart';
import '../helpers/notification_fakes.dart';

/// Stands in for the challenge list: change [list] and call notify.
class _Challenges extends ChangeNotifier {
  List<Challenge>? list;

  void set(List<Challenge> newList) {
    list = newList;
    notifyListeners();
  }
}

Challenge _challenge(
  String id, {
  String from = 'ann',
  String to = 'bob',
  String status = Challenge.pending,
  Map<String, ChallengeScore> scores = const {},
  String? winner,
}) {
  return Challenge(
    id: id,
    fromUid: from,
    fromNickname: from.toUpperCase(),
    toUid: to,
    toNickname: to.toUpperCase(),
    status: status,
    category: null,
    difficulty: null,
    questions: const [],
    scores: scores,
    winnerUid: winner,
    createdAt: null,
  );
}

void main() {
  late FakeNotificationService service;
  late MemoryNotificationStateStore store;
  late SettingsProvider settings;
  late DateTime now;
  late NotificationCoordinator coordinator;

  NotificationCoordinator make() => NotificationCoordinator(
    service: service,
    store: store,
    settings: settings,
    clock: () => now,
  );

  Future<HomeProvider> homeWith({
    List<DateTime> played = const [],
    bool done = false,
  }) async {
    final daily = FakeDailyStore();
    final home = HomeProvider(
      uid: 'bob',
      history: FakePlayHistory(played),
      dailyStore: daily,
      loadCategories: () async => const [TriviaCategory(id: 9, name: 'Books')],
      clock: () => now,
    );
    await home.refresh();
    if (done) {
      await home.markDailyDone();
    }
    return home;
  }

  setUp(() {
    service = FakeNotificationService();
    store = MemoryNotificationStateStore();
    settings = SettingsProvider(store: MemorySettingsStore());
    now = DateTime(2026, 12, 20, 10);
    coordinator = make();
  });

  tearDown(() => coordinator.dispose());

  group('start', () {
    test('starts the service once, and asks for permission once', () async {
      service.allowed = false;

      await coordinator.start('bob');
      await coordinator.start('bob');

      expect(service.initializations, 1);
      expect(service.permissionRequests, 1);
      expect(store.asked, isTrue);
    });

    test('does not ask again on a later run', () async {
      service.allowed = false;
      store.asked = true;

      await coordinator.start('bob');

      expect(service.permissionRequests, 0);
      expect(coordinator.permissionBlocked, isTrue);
    });

    test('does not ask when permission is already given', () async {
      await coordinator.start('bob');

      expect(service.permissionRequests, 0);
      expect(coordinator.permissionBlocked, isFalse);
    });

    test('remembers that the phone blocks notifications', () async {
      service.allowed = false;
      service.grantWhenAsked = false;

      await coordinator.start('bob');

      expect(coordinator.permissionBlocked, isTrue);
    });

    test('does not ask when every notification is off', () async {
      service.allowed = false;
      await settings.update(
        (s) => s.copyWith(
          notifyChallenges: false,
          notifyResults: false,
          dailyReminder: false,
          streakReminder: false,
        ),
      );

      await coordinator.start('bob');

      expect(service.permissionRequests, 0);
    });
  });

  group('challenges', () {
    test('a new challenge is shown and remembered', () async {
      await coordinator.start('bob');
      final source = _Challenges()..list = [];
      coordinator.watchChallenges(source, () => source.list);

      source.set([_challenge('c1')]);
      await coordinator.idle;

      expect(service.shown, hasLength(1));
      expect(service.shown.single.payload, 'challenge:c1');
      expect(store.handled['bob'], contains('invite:c1'));
    });

    test('the first list of a new install is not announced', () async {
      await coordinator.start('bob');
      final source = _Challenges()..list = [_challenge('c1')];

      coordinator.watchChallenges(source, () => source.list);
      await coordinator.idle;

      expect(service.shown, isEmpty);
      expect(store.handled['bob'], contains('invite:c1'));
    });

    test(
      'a challenge that arrived while the app was closed is shown',
      () async {
        store.handled['bob'] = {'invite:c1'};
        await coordinator.start('bob');
        final source = _Challenges()
          ..list = [_challenge('c1'), _challenge('c2')];

        coordinator.watchChallenges(source, () => source.list);
        await coordinator.idle;

        expect(service.shown.map((n) => n.payload), ['challenge:c2']);
      },
    );

    test('the same challenge is not shown again after a restart', () async {
      await coordinator.start('bob');
      final source = _Challenges()..list = [];
      coordinator.watchChallenges(source, () => source.list);
      source.set([_challenge('c1')]);
      await coordinator.idle;
      coordinator.dispose();

      coordinator = make();
      await coordinator.start('bob');
      final again = _Challenges()..list = [_challenge('c1')];
      coordinator.watchChallenges(again, () => again.list);
      await coordinator.idle;

      expect(service.shown, hasLength(1));
    });

    test('a finished challenge shows its result', () async {
      await coordinator.start('bob');
      final waiting = _challenge(
        'c1',
        status: Challenge.accepted,
        scores: {'bob': ChallengeScore(points: 1, correct: 1, timeMs: 1)},
      );
      final source = _Challenges()..list = [waiting];
      coordinator.watchChallenges(source, () => source.list);

      source.set([
        _challenge(
          'c1',
          status: Challenge.completed,
          scores: {
            'bob': ChallengeScore(points: 1, correct: 1, timeMs: 1),
            'ann': ChallengeScore(points: 9, correct: 9, timeMs: 1),
          },
          winner: 'ann',
        ),
      ]);
      await coordinator.idle;

      expect(service.shown.single.title, 'Challenge result is ready');
    });

    test('a turned-off kind is not shown', () async {
      await settings.update((s) => s.copyWith(notifyChallenges: false));
      await coordinator.start('bob');
      final source = _Challenges()..list = [];
      coordinator.watchChallenges(source, () => source.list);

      source.set([_challenge('c1')]);
      await coordinator.idle;

      expect(service.shown, isEmpty);
    });

    test('nothing is shown before start', () async {
      final source = _Challenges()..list = [];
      coordinator.watchChallenges(source, () => source.list);

      source.set([_challenge('c1')]);
      await coordinator.idle;

      expect(service.shown, isEmpty);
    });

    test('stops watching when told to', () async {
      await coordinator.start('bob');
      final source = _Challenges()..list = [];
      coordinator.watchChallenges(source, () => source.list);
      coordinator.unwatchChallenges();

      source.set([_challenge('c1')]);
      await coordinator.idle;

      expect(service.shown, isEmpty);
    });
  });

  group('reminders', () {
    test('plans the daily reminder from the home numbers', () async {
      await coordinator.start('bob');

      coordinator.watchHome(await homeWith());
      await coordinator.idle;

      final daily = service.scheduled[1]!;
      expect(daily.at, DateTime(2026, 12, 20, 18));
      expect(daily.notification.body, contains('Books'));
    });

    test('plans the streak reminder when there is a streak', () async {
      await coordinator.start('bob');
      final yesterday = DateTime(2026, 12, 19, 9);

      coordinator.watchHome(await homeWith(played: [yesterday]));
      await coordinator.idle;

      expect(service.scheduled[2]!.at, DateTime(2026, 12, 20, 20));
    });

    test(
      'finishing the daily challenge moves the reminder to tomorrow',
      () async {
        await coordinator.start('bob');
        final home = await homeWith();
        coordinator.watchHome(home);
        await coordinator.idle;
        expect(service.scheduled[1]!.at, DateTime(2026, 12, 20, 18));

        await home.markDailyDone();
        await coordinator.idle;

        expect(service.scheduled[1]!.at, DateTime(2026, 12, 21, 18));
      },
    );

    test('a game played today moves the streak reminder to tomorrow', () async {
      await coordinator.start('bob');
      final played = [DateTime(2026, 12, 19, 9)];
      final history = FakePlayHistory(played);
      final home = HomeProvider(
        uid: 'bob',
        history: history,
        dailyStore: FakeDailyStore(),
        loadCategories: () async => const [],
        clock: () => now,
      );
      await home.refresh();
      coordinator.watchHome(home);
      await coordinator.idle;
      expect(service.scheduled[2]!.at, DateTime(2026, 12, 20, 20));

      history.times = [...played, DateTime(2026, 12, 20, 11)];
      await home.refresh();
      await coordinator.idle;

      expect(service.scheduled[2]!.at, DateTime(2026, 12, 21, 20));
    });

    test('turning the daily reminder off cancels it', () async {
      await coordinator.start('bob');
      coordinator.watchHome(await homeWith());
      await coordinator.idle;
      expect(service.scheduled, contains(1));

      await settings.update((s) => s.copyWith(dailyReminder: false));
      await coordinator.idle;

      expect(service.scheduled, isNot(contains(1)));
    });

    test('changing the time plans the reminder at the new time', () async {
      await coordinator.start('bob');
      coordinator.watchHome(await homeWith());
      await coordinator.idle;

      await settings.update((s) => s.copyWith(reminderMinutes: 15 * 60 + 30));
      await coordinator.idle;

      expect(service.scheduled[1]!.at, DateTime(2026, 12, 20, 15, 30));
    });

    test('an unrelated setting does not plan again', () async {
      await coordinator.start('bob');
      coordinator.watchHome(await homeWith());
      await coordinator.idle;
      final cancels = service.cancelled.length;

      await settings.update((s) => s.copyWith(soundEffects: false));
      await coordinator.idle;

      expect(service.cancelled.length, cancels);
    });

    test('the same numbers again do not plan again', () async {
      await coordinator.start('bob');
      final home = await homeWith();
      coordinator.watchHome(home);
      await coordinator.idle;
      final cancels = service.cancelled.length;

      await home.refresh();
      await coordinator.idle;

      expect(service.cancelled.length, cancels);
    });

    test('nothing is planned before the home numbers are known', () async {
      await coordinator.start('bob');

      coordinator.reschedule();
      await coordinator.idle;

      expect(service.scheduled, isEmpty);
    });

    test('signing out cancels the reminders', () async {
      await coordinator.start('bob');
      coordinator.watchHome(await homeWith());
      await coordinator.idle;

      await coordinator.stop();

      expect(service.scheduled, isEmpty);
    });
  });

  group('permission when a setting is turned on', () {
    test('asks again when the player turns one on', () async {
      await settings.update((s) => s.copyWith(dailyReminder: false));
      await coordinator.start('bob');
      service.allowed = false;
      service.grantWhenAsked = true;

      await settings.update((s) => s.copyWith(dailyReminder: true));
      await coordinator.idle;

      expect(service.permissionRequests, 1);
      expect(coordinator.permissionBlocked, isFalse);
    });

    test('says so when the phone still blocks them', () async {
      await settings.update((s) => s.copyWith(dailyReminder: false));
      await coordinator.start('bob');
      service.allowed = false;
      service.grantWhenAsked = false;

      await settings.update((s) => s.copyWith(dailyReminder: true));
      await coordinator.idle;

      expect(coordinator.permissionBlocked, isTrue);
    });
  });

  group('taps', () {
    test('a tap opens the screen it is about', () async {
      await coordinator.start('bob');
      final opened = <NotificationTarget>[];
      coordinator.attachScreen(opened.add);

      service.tap('challenge:c7');

      expect(opened, [NotificationTarget.challenge('c7')]);
    });

    test('a tap that started the app waits for the home screen', () async {
      service.launched = 'daily';
      await coordinator.start('bob');
      final opened = <NotificationTarget>[];

      expect(opened, isEmpty);
      coordinator.attachScreen(opened.add);

      expect(opened, [NotificationTarget.daily]);
    });

    test('a tap is delivered once', () async {
      service.launched = 'streak';
      await coordinator.start('bob');
      final first = <NotificationTarget>[];
      coordinator.attachScreen(first.add);
      coordinator.detachScreen();
      final second = <NotificationTarget>[];

      coordinator.attachScreen(second.add);

      expect(first, hasLength(1));
      expect(second, isEmpty);
    });

    test('a tap while no screen is up is held', () async {
      await coordinator.start('bob');

      service.tap('streak');
      final opened = <NotificationTarget>[];
      coordinator.attachScreen(opened.add);

      expect(opened, [NotificationTarget.streak]);
    });

    test('an unknown payload does nothing', () async {
      await coordinator.start('bob');
      final opened = <NotificationTarget>[];
      coordinator.attachScreen(opened.add);

      service.tap('whatever');
      service.tap('');

      expect(opened, isEmpty);
    });
  });

  test('sendTest shows a notification', () async {
    await coordinator.start('bob');

    await coordinator.sendTest();

    expect(service.shown.single.body, contains('working'));
  });
}
