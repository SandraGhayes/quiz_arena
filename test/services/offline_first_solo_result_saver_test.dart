import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/offline_first_solo_result_saver.dart';
import 'package:quiz_arena/services/pending_score_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fake_solo_result_saver.dart';
import '../helpers/test_database.dart';

void main() {
  late Database db;
  late PendingScoreStore store;
  late FakeSoloResultSaver online;
  late int afterUploadCalls;
  late OfflineFirstSoloResultSaver saver;

  setUp(() async {
    db = await openTestDatabase();
    store = PendingScoreStore(() async => db);
    online = FakeSoloResultSaver();
    afterUploadCalls = 0;
    saver = OfflineFirstSoloResultSaver(
      online: online,
      store: store,
      uploadTimeout: const Duration(milliseconds: 50),
      afterUpload: () async {
        afterUploadCalls++;
      },
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('uses the game id from the online saver', () {
    expect(saver.newGameId(), 'game-from-firestore');
  });

  test('online: uploads the score and leaves nothing pending', () async {
    await saver.save(makeSummary('g1'));

    expect(online.uploaded.map((s) => s.gameId), ['g1']);
    expect(await store.count(), 0);
    expect(await db.query('matches'), hasLength(1));
  });

  test('offline: keeps the score on the phone without failing', () async {
    online.offline = true;

    await saver.save(makeSummary('g1'));

    expect(online.uploaded, isEmpty);
    expect(await store.count(), 1);
    expect((await db.query('pending_scores')).single['attempts'], 1);
  });

  test('a slow upload times out and the score stays pending', () async {
    online.neverAnswers = true;

    await saver.save(makeSummary('g1'));

    expect(await store.count(), 1);
  });

  test('asks for the other saved scores only after a successful upload',
      () async {
    online.offline = true;
    await saver.save(makeSummary('g1'));
    expect(afterUploadCalls, 0);

    online.offline = false;
    await saver.save(makeSummary('g2'));
    expect(afterUploadCalls, 1);
  });
}
