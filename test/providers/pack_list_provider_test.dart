import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/providers/pack_list_provider.dart';
import 'package:quiz_arena/services/pack_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/pack_test_data.dart';
import '../helpers/test_database.dart';

void main() {
  late Database db;
  late PackRepository repository;
  late PackListProvider provider;

  setUp(() async {
    db = await openTestDatabase();
    repository = PackRepository(() async => db);
    provider = PackListProvider(repository);
  });

  tearDown(() async {
    provider.dispose();
    await db.close();
  });

  test('loads the saved packs', () async {
    await repository.createPack(
      title: 'Flutter Basics',
      questions: [makePackQuestion('What is Flutter?')],
    );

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
    await repository.createPack(
      title: 'Flutter Basics',
      questions: [makePackQuestion('What is Flutter?')],
    );
    await provider.load();

    bool deleted = await provider.deletePack(provider.packs.single.id);

    expect(deleted, isTrue);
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
}
