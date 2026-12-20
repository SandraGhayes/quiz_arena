import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/offline_first_solo_result_saver.dart';
import 'package:quiz_arena/services/pending_score_store.dart';
import 'package:quiz_arena/services/score_sync.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fake_solo_result_saver.dart';
import '../helpers/test_database.dart';

Future<void> waitUntil(Future<bool> Function() condition) async {
  for (int i = 0; i < 200; i++) {
    if (await condition()) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('The condition was never met');
}

void main() {
  late Database db;
  late PendingScoreStore store;
  late FakeSoloResultSaver uploader;
  late int uploadersCreated;
  late ScoreSync sync;
  late StreamController<List<ConnectivityResult>> connectivity;

  setUp(() async {
    db = await openTestDatabase();
    store = PendingScoreStore(() async => db);
    uploader = FakeSoloResultSaver();
    uploadersCreated = 0;
    sync = ScoreSync(
      store: store,
      createUploader: () {
        uploadersCreated++;
        return uploader;
      },
      uploadTimeout: const Duration(milliseconds: 50),
    );
    connectivity = StreamController<List<ConnectivityResult>>.broadcast();
  });

  tearDown(() async {
    await sync.dispose();
    await connectivity.close();
    await db.close();
  });

  test('uploads every saved score and removes it from the queue', () async {
    await store.add(makeSummary('g1'));
    await store.add(makeSummary('g2'));

    int uploaded = await sync.syncNow();

    expect(uploaded, 2);
    expect(uploader.uploaded.map((s) => s.gameId), ['g1', 'g2']);
    expect(await store.count(), 0);
  });

  test('guest points stay local until the same UID upgrades', () async {
    const guestUid = 'guest-uid';
    final saver = OfflineFirstSoloResultSaver(
      online: uploader,
      store: store,
      localOnly: true,
    );
    var registered = false;
    final guestSync = ScoreSync(
      store: store,
      createUploader: () => uploader,
      canUpload: (uid) => registered && uid == guestUid,
    );
    addTearDown(guestSync.dispose);

    await saver.save(makeSummary('guest-game', uid: guestUid));
    await saver.save(makeSummary('guest-game', uid: guestUid));
    await store.add(makeSummary('other-game'));
    expect(await store.pendingPoints(guestUid), 420);
    expect(await guestSync.syncNow(), 0);
    expect(uploader.attempts, 0);

    registered = true;
    uploader.offline = true;
    expect(await guestSync.syncNow(), 0);
    expect(await store.pendingPoints(guestUid), 420);

    uploader.offline = false;
    expect(await guestSync.syncNow(), 1);
    expect(uploader.uploaded.single.uid, guestUid);
    expect(uploader.uploaded.single.points, 420);
    expect(await store.pendingPoints(guestUid), 0);
    expect(await store.pendingPoints('user-1'), 420);
  });

  test('keeps scores that fail and uploads them on a later sync', () async {
    await store.add(makeSummary('g1'));
    uploader.offline = true;

    expect(await sync.syncNow(), 0);
    expect(await store.count(), 1);

    uploader.offline = false;
    expect(await sync.syncNow(), 1);
    expect(await store.count(), 0);
  });

  test('a sync asked for during a failing sync still uploads', () async {
    await store.add(makeSummary('g1'));
    uploader.offline = true;

    Future<int> first = sync.syncNow();
    await waitUntil(() async => uploader.attempts == 1);
    uploader.offline = false;
    Future<int> second = sync.syncNow();
    await Future.wait([first, second]);

    expect(await store.count(), 0);
    expect(uploader.uploaded.map((s) => s.gameId), ['g1']);
  });

  test('two syncs at the same time upload each score only once', () async {
    await store.add(makeSummary('g1'));
    await store.add(makeSummary('g2'));

    List<int> results = await Future.wait([sync.syncNow(), sync.syncNow()]);

    expect(results, [2, 2]);
    expect(uploader.attempts, 2);
    expect(uploader.uploaded, hasLength(2));
  });

  test('does not create the uploader when nothing is waiting', () async {
    await sync.syncNow();

    expect(uploadersCreated, 0);
  });

  test('syncs on start and again when the connection comes back', () async {
    await store.add(makeSummary('g1'));
    uploader.offline = true;

    sync.start(connectivity.stream);
    await waitUntil(() async => uploader.attempts == 1);
    expect(await store.count(), 1);

    uploader.offline = false;
    connectivity.add([ConnectivityResult.wifi]);

    await waitUntil(() async => await store.count() == 0);
    expect(uploader.uploaded.map((s) => s.gameId), ['g1']);
  });

  test('ignores connectivity changes without a connection', () async {
    await store.add(makeSummary('g1'));
    uploader.offline = true;
    sync.start(connectivity.stream);
    await waitUntil(() async => uploader.attempts == 1);

    connectivity.add([ConnectivityResult.none]);
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(uploader.attempts, 1);
  });

  test('recognises which connectivity results mean a connection', () {
    expect(ScoreSync.hasConnection([ConnectivityResult.wifi]), isTrue);
    expect(ScoreSync.hasConnection([ConnectivityResult.mobile]), isTrue);
    expect(ScoreSync.hasConnection([ConnectivityResult.none]), isFalse);
    expect(ScoreSync.hasConnection([]), isFalse);
  });
}
