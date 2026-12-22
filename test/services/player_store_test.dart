import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/user_model.dart';
import 'package:quiz_arena/services/pending_score_store.dart';
import 'package:quiz_arena/services/player_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fake_solo_result_saver.dart';
import '../helpers/test_database.dart';

const UserProfile ahmed = UserProfile(
  uid: 'user-1',
  nickname: 'Ahmed',
  nicknameLower: 'ahmed',
  totalPoints: 1450,
);

const LocalPlayer ahmedPlayer = LocalPlayer(
  uid: 'user-1',
  nickname: 'Ahmed',
  isGuest: false,
  totalPoints: 1450,
);

class _CountingStore extends PlayerStore {
  _CountingStore(super.database);

  int saves = 0;

  @override
  Future<void> save(LocalPlayer player) {
    saves++;
    return super.save(player);
  }
}

void main() {
  late Database db;
  late PlayerStore store;

  setUp(() async {
    db = await openTestDatabase();
    store = PlayerStore(() async => db);
  });

  tearDown(() async {
    await db.close();
  });

  group('playerFor', () {
    test('a guest is saved as a guest with no points', () {
      LocalPlayer? player = PlayerStore.playerFor(uid: 'guest-1', isGuest: true);

      expect(player!.isGuest, isTrue);
      expect(player.nickname, PlayerStore.guestNickname);
      expect(player.totalPoints, 0);
    });

    test('an account uses its profile', () {
      expect(
        PlayerStore.playerFor(uid: 'user-1', isGuest: false, profile: ahmed),
        ahmedPlayer,
      );
    });

    test('nothing is saved before the profile is loaded or complete', () {
      expect(PlayerStore.playerFor(uid: 'user-1', isGuest: false), isNull);
      expect(
        PlayerStore.playerFor(
          uid: 'user-1',
          isGuest: false,
          profile: const UserProfile(uid: 'user-1', nickname: 'Ahmed'),
        ),
        isNull,
      );
      expect(
        PlayerStore.playerFor(uid: 'other', isGuest: false, profile: ahmed),
        isNull,
      );
    });
  });

  group('save', () {
    test('saves the nickname, guest flag and points', () async {
      await store.save(ahmedPlayer);

      expect(await store.get('user-1'), ahmedPlayer);
    });

    test('saving again updates the same row', () async {
      await store.save(ahmedPlayer);
      const LocalPlayer renamed = LocalPlayer(
        uid: 'user-1',
        nickname: 'Ahmed_A',
        isGuest: false,
        totalPoints: 1900,
      );

      await store.save(renamed);

      expect(await store.get('user-1'), renamed);
      expect(await db.query('players'), hasLength(1));
    });

    test('replaces the placeholder written with an offline score', () async {
      await PendingScoreStore(() async => db).add(makeSummary('g1', uid: 'user-1'));
      expect(
        (await store.get('user-1'))!.nickname,
        PendingScoreStore.placeholderNickname,
      );

      await store.save(ahmedPlayer);

      expect(await store.get('user-1'), ahmedPlayer);
    });

    test('a later offline score keeps the real nickname', () async {
      await store.save(ahmedPlayer);

      await PendingScoreStore(() async => db).add(makeSummary('g1', uid: 'user-1'));

      expect(await store.get('user-1'), ahmedPlayer);
    });

    test('returns null for an unknown player', () async {
      expect(await store.get('nobody'), isNull);
    });
  });

  group('LocalPlayerRecorder', () {
    late _CountingStore counting;
    late ValueNotifier<int> changes;
    late LocalPlayer? current;
    late LocalPlayerRecorder recorder;

    setUp(() {
      counting = _CountingStore(() async => db);
      changes = ValueNotifier<int>(0);
      current = null;
      recorder = LocalPlayerRecorder(
        store: counting,
        changes: changes,
        currentPlayer: () => current,
      );
    });

    tearDown(() {
      recorder.dispose();
      changes.dispose();
    });

    test('saves the player when it becomes known', () async {
      recorder.start();
      expect(counting.saves, 0);

      current = ahmedPlayer;
      await recorder.record();

      expect(counting.saves, 1);
      expect(await counting.get('user-1'), ahmedPlayer);
    });

    test('does not save the same player twice', () async {
      current = ahmedPlayer;
      recorder.start();
      await recorder.record();
      await recorder.record();

      expect(counting.saves, 1);
    });

    test('saves again when the points change', () async {
      current = ahmedPlayer;
      recorder.start();
      await recorder.record();

      current = const LocalPlayer(
        uid: 'user-1',
        nickname: 'Ahmed',
        isGuest: false,
        totalPoints: 2000,
      );
      await recorder.record();

      expect(counting.saves, 2);
      expect((await counting.get('user-1'))!.totalPoints, 2000);
    });

    test('stops listening after dispose', () async {
      recorder.start();
      recorder.dispose();
      current = ahmedPlayer;

      changes.value++;
      await Future<void>.delayed(Duration.zero);

      expect(counting.saves, 0);
    });
  });
}
