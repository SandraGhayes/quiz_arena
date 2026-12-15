import 'package:sqflite_common/sqlite_api.dart';

import '../models/game_result.dart';

/// Reads the games saved in the local `matches` table (solo games and
/// challenge attempts) so the history screen can show them offline, and
/// can show games that are still waiting to be uploaded.
class LocalMatchHistory {
  final Future<Database> Function() _database;

  LocalMatchHistory(this._database);

  /// Games of [uid], newest first. With [onlyWaiting] only the games that
  /// still have a pending_scores row (not uploaded yet) are returned.
  Future<List<GameResult>> matches(
    String uid, {
    bool onlyWaiting = false,
  }) async {
    Database db = await _database();
    List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT m.*, p.match_id AS pending_id FROM matches m '
      'LEFT JOIN pending_scores p ON p.match_id = m.id '
      'WHERE m.player_uid = ? '
      '${onlyWaiting ? 'AND p.match_id IS NOT NULL ' : ''}'
      'ORDER BY m.played_at DESC',
      [uid],
    );
    return rows.map((row) => _toResult(row, uid)).toList();
  }

  /// Uses the same id as the Firestore result, so a game that is both on
  /// the phone and in Firestore can be shown once.
  static String resultIdFor(String matchId, String mode, String uid) {
    if (mode == GameResult.challenge) {
      return matchId;
    }
    return '${matchId}_$uid';
  }

  GameResult _toResult(Map<String, Object?> row, String uid) {
    String mode = row['mode'] as String;
    return GameResult(
      id: resultIdFor(row['id'] as String, mode, uid),
      mode: mode,
      category: row['category'] as String?,
      difficulty: row['difficulty'] as String?,
      points: row['points'] as int,
      correct: row['correct'] as int,
      totalQuestions: row['total_questions'] as int,
      timeMs: row['time_ms'] as int,
      bestStreak: row['best_streak'] as int,
      outcome: null,
      opponentNickname: null,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['played_at'] as int),
      waitingToUpload: row['pending_id'] != null,
    );
  }
}
