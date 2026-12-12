import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/trivia_category.dart';
import 'package:quiz_arena/services/category_cache.dart';
import 'package:sqflite_common/sqlite_api.dart';

import '../helpers/test_database.dart';

void main() {
  late Database db;
  late CategoryCache cache;

  setUp(() async {
    db = await openTestDatabase();
    cache = CategoryCache(() async => db);
  });

  tearDown(() => db.close());

  test('saved categories can be loaded again', () async {
    await cache.saveCategories(const [
      TriviaCategory(id: 17, name: 'Science & Nature'),
      TriviaCategory(id: 9, name: 'General Knowledge'),
    ]);

    final loaded = await cache.getCategories();
    expect(loaded.map((c) => c.id), [9, 17]);
    expect(loaded.map((c) => c.name), [
      'General Knowledge',
      'Science & Nature',
    ]);
  });

  test('saving again replaces the old list', () async {
    await cache.saveCategories(const [
      TriviaCategory(id: 9, name: 'General Knowledge'),
      TriviaCategory(id: 10, name: 'Books'),
    ]);
    await cache.saveCategories(const [TriviaCategory(id: 11, name: 'Film')]);

    final loaded = await cache.getCategories();
    expect(loaded.map((c) => c.name), ['Film']);
  });

  test('saving an empty list keeps the old one', () async {
    await cache.saveCategories(const [TriviaCategory(id: 11, name: 'Film')]);
    await cache.saveCategories(const []);

    expect(await cache.getCategories(), hasLength(1));
  });

  test('an empty cache gives an empty list', () async {
    expect(await cache.getCategories(), isEmpty);
  });
}
