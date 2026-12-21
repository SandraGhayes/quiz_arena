import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/question_pack.dart';
import 'package:quiz_arena/services/local_database.dart';
import 'package:quiz_arena/services/pack_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/pack_test_data.dart';
import '../helpers/test_database.dart';

/// Several accounts and guests can use one phone, one after the other.
void main() {
  late Database db;
  late PackRepository repository;

  setUp(() async {
    db = await openTestDatabase();
    repository = PackRepository(() async => db);
  });

  tearDown(() => db.close());

  Future<QuestionPack> create(String owner, {String title = 'Pack'}) {
    return repository.createPack(
      title: title,
      questions: [makePackQuestion('Which one?')],
      ownerUid: owner,
    );
  }

  Future<List<String>> titles(String owner) async => [
    for (final pack in await repository.listPacks(ownerUid: owner)) pack.title,
  ];

  test('a pack is only listed for the account that made it', () async {
    await create('account-a', title: 'From A');
    await create('guest', title: 'From the guest');

    expect(await titles('account-a'), ['From A']);
    expect(await titles('guest'), ['From the guest']);
    expect(await titles('account-b'), isEmpty);
  });

  test('another account can download a pack made on the same phone', () async {
    final original = await create('account-a', title: 'From A');
    final shared = original.sharedBy(uid: 'account-a', nickname: 'omar');

    final copy = await repository.saveDownloadedPack(
      shared,
      ownerUid: 'account-b',
    );

    expect(copy.isDownloaded, isTrue);
    expect(copy.sharedId, original.id);
    expect(await titles('account-b'), ['From A']);
    final mine = await repository.listPacks(ownerUid: 'account-a');
    expect(mine.single.canEdit, isTrue);

    // Downloading again updates the copy instead of adding another.
    await repository.saveDownloadedPack(shared, ownerUid: 'account-b');
    expect(await titles('account-b'), hasLength(1));
  });

  test('your own pack is still not replaced by a download', () async {
    final original = await create('account-a');

    expect(
      () => repository.saveDownloadedPack(original, ownerUid: 'account-a'),
      throwsStateError,
    );
  });

  test('upgrading the phone database keeps the saved packs', () async {
    sqfliteFfiInit();
    final old = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    addTearDown(old.close);
    await old.execute(
      'CREATE TABLE question_packs (id TEXT PRIMARY KEY, title TEXT NOT NULL, '
      'description TEXT, author_uid TEXT, author_nickname TEXT, '
      'is_shared INTEGER NOT NULL DEFAULT 0, '
      'is_downloaded INTEGER NOT NULL DEFAULT 0, '
      'created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL)',
    );
    await old.execute(
      'CREATE TABLE pack_questions (id INTEGER PRIMARY KEY, pack_id TEXT, '
      'position INTEGER, text TEXT, correct_answer TEXT, '
      'incorrect_answers TEXT)',
    );
    Future<void> insert(String id, String? author) =>
        old.insert('question_packs', {
          'id': id,
          'title': id,
          'author_uid': author,
          'created_at': 0,
          'updated_at': 0,
        });
    await insert('shared-by-a', 'account-a');
    await insert('never-shared', null);

    await LocalDatabase.upgradeTables(old, 1, LocalDatabase.version);
    final upgraded = PackRepository(() async => old);

    // The shared one is known to be A's. The other goes to whoever opens
    // their packs first.
    final forB = await upgraded.listPacks(ownerUid: 'account-b');
    expect(forB.map((pack) => pack.id), ['never-shared']);
    final forA = await upgraded.listPacks(ownerUid: 'account-a');
    expect(forA.map((pack) => pack.id), ['shared-by-a']);
  });
}
