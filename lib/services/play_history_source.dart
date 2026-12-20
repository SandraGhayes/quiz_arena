import 'package:sqflite_common/sqlite_api.dart';

/// When the player played, for the streak on the home screen.
abstract class PlayHistorySource {
  Future<List<DateTime>> playTimes(String uid);
}

/// Reads the `played_at` column of the local `matches` table. That table
/// holds every solo game and friend challenge of this phone, also for guests
/// and games that are not uploaded yet, so the streak works offline.
class LocalPlayHistorySource implements PlayHistorySource {
  final Future<Database> Function() _database;

  LocalPlayHistorySource(this._database);

  @override
  Future<List<DateTime>> playTimes(String uid) async {
    final Database db = await _database();
    final List<Map<String, Object?>> rows = await db.query(
      'matches',
      columns: ['played_at'],
      where: 'player_uid = ?',
      whereArgs: [uid],
      orderBy: 'played_at DESC',
    );
    return [
      for (Map<String, Object?> row in rows)
        DateTime.fromMillisecondsSinceEpoch(row['played_at'] as int),
    ];
  }
}

/// Used when there is no local database (some tests): no games played.
class NoPlayHistory implements PlayHistorySource {
  const NoPlayHistory();

  @override
  Future<List<DateTime>> playTimes(String uid) async => const [];
}
