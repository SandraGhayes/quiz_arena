import 'package:sqflite_common/sqlite_api.dart';

import '../models/trivia_category.dart';

/// Keeps the last category list from the API in SQLite, so the setup
/// screens also work without internet.
class CategoryCache {
  static const String table = 'categories';

  final Future<Database> Function() _database;

  CategoryCache(this._database);

  /// Replaces the whole saved list. Runs in one transaction, so the old
  /// list is kept if something goes wrong.
  Future<void> saveCategories(List<TriviaCategory> categories) async {
    if (categories.isEmpty) {
      return;
    }
    Database db = await _database();
    await db.transaction((txn) async {
      Batch batch = txn.batch();
      batch.delete(table);
      for (TriviaCategory category in categories) {
        batch.insert(
          table,
          category.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<TriviaCategory>> getCategories() async {
    Database db = await _database();
    List<Map<String, Object?>> rows = await db.query(table, orderBy: 'id');
    return rows.map(TriviaCategory.fromMap).toList();
  }
}
