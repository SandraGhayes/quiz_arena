import 'package:quiz_arena/services/local_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Database> openTestDatabase() async {
  sqfliteFfiInit();
  return databaseFactoryFfi.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(
      version: LocalDatabase.version,
      singleInstance: false,
      onConfigure: LocalDatabase.configure,
      onCreate: LocalDatabase.createTables,
    ),
  );
}

Future<int> countCachedQuestions(Database db, {int? used}) async {
  List<Map<String, Object?>> rows = await db.query(
    'cached_questions',
    where: used == null ? null : 'used = ?',
    whereArgs: used == null ? null : [used],
  );
  return rows.length;
}
