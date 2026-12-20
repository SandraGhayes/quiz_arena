import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/daily_challenge.dart';
import 'package:quiz_arena/services/daily_challenge_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  DailyChallenge dayOf(int day) =>
      DailyChallenge(day: DateTime(2026, 12, day), category: null);

  group('PreferencesDailyChallengeStore', () {
    test('a challenge is not done before it is marked', () async {
      final store = PreferencesDailyChallengeStore();

      expect(await store.isDone('amy', dayOf(20)), isFalse);
    });

    test('a marked challenge is done, and survives a restart', () async {
      await PreferencesDailyChallengeStore().markDone('amy', dayOf(20));

      expect(
        await PreferencesDailyChallengeStore().isDone('amy', dayOf(20)),
        isTrue,
      );
    });

    test('tomorrow\'s challenge is not done', () async {
      final store = PreferencesDailyChallengeStore();
      await store.markDone('amy', dayOf(20));

      expect(await store.isDone('amy', dayOf(21)), isFalse);
    });

    test('each player has their own flag on a shared phone', () async {
      final store = PreferencesDailyChallengeStore();
      await store.markDone('amy', dayOf(20));

      expect(await store.isDone('bob', dayOf(20)), isFalse);
    });
  });
}
