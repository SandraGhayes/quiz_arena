import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/providers/shared_packs_provider.dart';
import 'package:quiz_arena/services/pack_repository.dart';
import 'package:quiz_arena/services/pack_sharing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fake_shared_pack_store.dart';
import '../helpers/test_database.dart';

void main() {
  late Database db;
  late PackRepository repository;
  late FakeSharedPackStore store;
  late SharedPacksProvider provider;

  setUp(() async {
    db = await openTestDatabase();
    repository = PackRepository(() async => db);
    store = FakeSharedPackStore();
    provider = SharedPacksProvider(
      PackSharing(
        packs: repository,
        store: store,
        nicknameOf: (uid) async => null,
      ),
      repository,
      uid: 'me',
    );
  });

  tearDown(() async {
    provider.dispose();
    await db.close();
  });

  test('loads packs shared by other players', () async {
    store.remote['p1'] = makeSharedPack('p1');
    store.remote['mine'] = makeSharedPack('mine', authorUid: 'me');

    await provider.load();

    expect(provider.packs.map((p) => p.id), ['p1']);
    expect(provider.isDownloaded(provider.packs.single), isFalse);
    expect(provider.error, isNull);
  });

  test('downloading marks the pack as downloaded', () async {
    store.remote['p1'] = makeSharedPack('p1');
    await provider.load();

    String message = await provider.download(provider.packs.single);

    expect(message, contains('Downloaded'));
    expect(provider.isDownloaded(provider.packs.single), isTrue);
    expect(provider.isBusy(provider.packs.single), isFalse);
    expect((await repository.getPack('p1'))!.isDownloaded, isTrue);
  });

  test('remembers packs downloaded earlier', () async {
    store.remote['p1'] = makeSharedPack('p1');
    await provider.load();
    await provider.download(provider.packs.single);

    await provider.load();

    expect(provider.isDownloaded(provider.packs.single), isTrue);
  });

  test('shows an error when offline', () async {
    store.offline = true;

    await provider.load();

    expect(provider.error, isNotNull);
    expect(provider.isLoading, isFalse);
  });
}
