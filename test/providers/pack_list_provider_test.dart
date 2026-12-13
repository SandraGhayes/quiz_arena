import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/question_pack.dart';
import 'package:quiz_arena/providers/pack_list_provider.dart';
import 'package:quiz_arena/services/pack_repository.dart';
import 'package:quiz_arena/services/pack_sharing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fake_shared_pack_store.dart';
import '../helpers/pack_test_data.dart';
import '../helpers/test_database.dart';

void main() {
  late Database db;
  late PackRepository repository;
  late FakeSharedPackStore store;
  late PackListProvider provider;

  setUp(() async {
    db = await openTestDatabase();
    repository = PackRepository(() async => db);
    store = FakeSharedPackStore();
    provider = PackListProvider(
      repository,
      sharing: PackSharing(
        packs: repository,
        store: store,
        nicknameOf: (uid) async => 'Ahmed',
      ),
      uid: 'me',
    );
  });

  tearDown(() async {
    provider.dispose();
    await db.close();
  });

  Future<QuestionPack> createPack() {
    return repository.createPack(
      title: 'Flutter Basics',
      authorUid: 'me',
      questions: [makePackQuestion('What is Flutter?')],
    );
  }

  test('loads the saved packs', () async {
    await createPack();

    await provider.load();

    expect(provider.isLoading, isFalse);
    expect(provider.error, isNull);
    expect(provider.packs.map((p) => p.title), ['Flutter Basics']);
  });

  test('shows an empty list when there are no packs', () async {
    await provider.load();

    expect(provider.packs, isEmpty);
    expect(provider.error, isNull);
  });

  test('deleting removes the pack from the list and the database', () async {
    await createPack();
    await provider.load();

    String message = await provider.deletePack(provider.packs.single);

    expect(message, startsWith('Deleted'));
    expect(provider.packs, isEmpty);
    expect(await repository.listPacks(), isEmpty);
  });

  test('shows an error when the packs cannot be loaded', () async {
    PackListProvider broken = PackListProvider(
      PackRepository(() async => throw StateError('no database')),
    );

    await broken.load();

    expect(broken.error, isNotNull);
    expect(broken.isLoading, isFalse);
    broken.dispose();
  });

  test('sharing updates the pack in the list', () async {
    await createPack();
    await provider.load();

    String message = await provider.share(provider.packs.single);

    expect(message, startsWith('Shared'));
    expect(provider.packs.single.isShared, isTrue);
    expect(provider.isBusy(provider.packs.single), isFalse);
    expect(store.remote, hasLength(1));
  });

  test('sharing again updates the online copy', () async {
    await createPack();
    await provider.load();
    await provider.share(provider.packs.single);

    String message = await provider.share(provider.packs.single);

    expect(message, startsWith('Updated'));
    expect(store.remote, hasLength(1));
  });

  test('a guest cannot share', () async {
    PackListProvider guest = PackListProvider(repository);
    await createPack();
    await guest.load();

    String message = await guest.share(guest.packs.single);

    expect(message, PackListProvider.loginToShare);
    expect(guest.canShare, isFalse);
    expect(store.remote, isEmpty);
    guest.dispose();
  });

  test('a failed share keeps the pack unshared and explains why', () async {
    await createPack();
    await provider.load();
    store.offline = true;

    String message = await provider.share(provider.packs.single);

    expect(message, contains('connection'));
    expect(provider.packs.single.isShared, isFalse);
  });

  test('stop sharing removes the online copy', () async {
    await createPack();
    await provider.load();
    await provider.share(provider.packs.single);

    await provider.unshare(provider.packs.single);

    expect(provider.packs.single.isShared, isFalse);
    expect(store.remote, isEmpty);
  });

  test('deleting a shared pack also removes the online copy', () async {
    await createPack();
    await provider.load();
    await provider.share(provider.packs.single);

    await provider.deletePack(provider.packs.single);

    expect(store.remote, isEmpty);
    expect(await repository.listPacks(), isEmpty);
  });

  test('a shared pack is kept when its online copy cannot be removed',
      () async {
    await createPack();
    await provider.load();
    await provider.share(provider.packs.single);
    store.offline = true;

    String message = await provider.deletePack(provider.packs.single);

    expect(message, contains('connection'));
    expect(provider.packs, hasLength(1));
    expect(await repository.listPacks(), hasLength(1));
  });
}
