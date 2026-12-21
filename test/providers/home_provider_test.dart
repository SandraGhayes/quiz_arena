import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/trivia_category.dart';
import 'package:quiz_arena/providers/home_provider.dart';

import '../helpers/home_fakes.dart';

void main() {
  final now = DateTime(2026, 12, 20, 12);
  const categories = [
    TriviaCategory(id: 9, name: 'General Knowledge'),
    TriviaCategory(id: 10, name: 'Books'),
  ];

  late FakePlayHistory history;
  late FakeDailyStore store;
  late Future<List<TriviaCategory>> Function() loadCategories;

  HomeProvider make() => HomeProvider(
    uid: 'amy',
    history: history,
    dailyStore: store,
    loadCategories: loadCategories,
    clock: () => now,
  );

  setUp(() {
    history = FakePlayHistory();
    store = FakeDailyStore();
    loadCategories = () async => categories;
  });

  group('HomeProvider', () {
    test('a new player has no streak and an open daily challenge', () async {
      final home = make();

      await home.refresh();

      expect(home.streak.current, 0);
      expect(home.dailyDone, isFalse);
      expect(home.daily?.day, DateTime(2026, 12, 20));
      expect(home.isLoading, isFalse);
    });

    test('the streak comes from the play history', () async {
      history.times = [DateTime(2026, 12, 20, 9), DateTime(2026, 12, 19, 9)];
      final home = make();

      await home.refresh();

      expect(home.streak.current, 2);
      expect(home.streak.playedToday, isTrue);
    });

    test('the daily challenge uses a category from the list', () async {
      final home = make();

      await home.refresh();

      expect(['General Knowledge', 'Books'], contains(home.daily?.category));
    });

    test('without categories the daily challenge is any category', () async {
      loadCategories = () async => throw StateError('offline');
      final home = make();

      await home.refresh();

      expect(home.daily?.category, isNull);
      expect(home.daily?.categoryLabel, 'Any category');
    });

    test(
      'markDailyDone shows it done now and keeps it for next time',
      () async {
        final home = make();
        await home.refresh();

        await home.markDailyDone();

        expect(home.dailyDone, isTrue);
        final next = make();
        await next.refresh();
        expect(next.dailyDone, isTrue);
      },
    );

    test('the done flag belongs to one player', () async {
      final home = make();
      await home.refresh();
      await home.markDailyDone();

      final other = HomeProvider(
        uid: 'bob',
        history: history,
        dailyStore: store,
        loadCategories: loadCategories,
        clock: () => now,
      );
      await other.refresh();

      expect(other.dailyDone, isFalse);
    });

    test('a new day opens a new daily challenge', () async {
      final home = make();
      await home.refresh();
      await home.markDailyDone();

      final tomorrow = HomeProvider(
        uid: 'amy',
        history: history,
        dailyStore: store,
        loadCategories: loadCategories,
        clock: () => now.add(const Duration(days: 1)),
      );
      await tomorrow.refresh();

      expect(tomorrow.dailyDone, isFalse);
    });

    test('an unreadable history shows no streak and says so', () async {
      history.fail = true;
      final home = make();

      await home.refresh();

      expect(home.streak.current, 0);
      expect(home.streakUnavailable, isTrue);
      expect(home.daily, isNotNull);
    });

    test('an unreadable done flag leaves the challenge open', () async {
      store.failReading = true;
      final home = make();

      await home.refresh();

      expect(home.dailyDone, isFalse);
      expect(home.daily, isNotNull);
    });

    test('a failed save still shows the challenge as done for now', () async {
      store.failWriting = true;
      final home = make();
      await home.refresh();

      await home.markDailyDone();

      expect(home.dailyDone, isTrue);
    });

    test('refresh tells listeners when it starts and when it ends', () async {
      final home = make();
      final states = <bool>[];
      home.addListener(() => states.add(home.isLoading));

      await home.refresh();

      expect(states.first, isTrue);
      expect(states.last, isFalse);
    });

    test(
      'a provider disposed during refresh does not notify afterwards',
      () async {
        final home = make();

        final running = home.refresh();
        home.dispose();

        await running;
      },
    );
  });
}
