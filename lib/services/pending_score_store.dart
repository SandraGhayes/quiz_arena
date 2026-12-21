import 'package:sqflite_common/sqlite_api.dart';

import '../models/player.dart';
import '../models/question.dart';
import '../models/solo_game_summary.dart';

class PendingScoreStore {
  static const String soloMode = 'solo';
  static const String placeholderNickname = 'Player';

  final Future<Database> Function() _database;

  PendingScoreStore(this._database);

  Future<void> add(SoloGameSummary summary) async {
    Database db = await _database();
    int now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      await txn.rawInsert(
        'INSERT OR IGNORE INTO players (uid, nickname) VALUES (?, ?)',
        [summary.uid, placeholderNickname],
      );
      await txn.rawInsert(
        'INSERT OR IGNORE INTO matches '
        '(id, player_uid, mode, category, difficulty, points, correct, '
        'total_questions, time_ms, best_streak, played_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          summary.gameId,
          summary.uid,
          soloMode,
          summary.category,
          summary.difficulty,
          summary.points,
          summary.correct,
          summary.totalQuestions,
          summary.timeMs,
          summary.bestStreak,
          summary.playedAt?.millisecondsSinceEpoch ?? now,
        ],
      );
      // Every answer, like ChallengeAttemptStore does, so an old game
      // can show what was chosen, the right answer and the time taken.
      List<PlayerAnswer> answers = summary.answers;
      List<Question> questions = summary.questions;
      for (int i = 0; i < answers.length && i < questions.length; i++) {
        await txn.rawInsert(
          'INSERT OR IGNORE INTO match_answers '
          '(match_id, question_index, question_text, chosen_answer, '
          'correct_answer, is_correct, time_ms, points) '
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
          [
            summary.gameId,
            i,
            questions[i].text,
            answers[i].answer,
            questions[i].correctAnswer,
            answers[i].isCorrect ? 1 : 0,
            answers[i].timeMs,
            answers[i].points,
          ],
        );
      }
      await txn.rawInsert(
        'INSERT OR IGNORE INTO pending_scores (match_id, uid, created_at) '
        'VALUES (?, ?, ?)',
        [summary.gameId, summary.uid, now],
      );
    });
  }

  Future<List<SoloGameSummary>> pending() async {
    Database db = await _database();
    List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT m.*, p.uid AS pending_uid FROM pending_scores p '
      'JOIN matches m ON m.id = p.match_id '
      'WHERE m.mode = ? '
      'ORDER BY p.created_at',
      [soloMode],
    );
    return rows.map(_toSummary).toList();
  }

  Future<void> remove(String gameId) async {
    Database db = await _database();
    await db.delete(
      'pending_scores',
      where: 'match_id = ?',
      whereArgs: [gameId],
    );
  }

  Future<void> recordFailure(String gameId, Object error) async {
    Database db = await _database();
    await db.rawUpdate(
      'UPDATE pending_scores SET attempts = attempts + 1, last_error = ? '
      'WHERE match_id = ?',
      [error.toString(), gameId],
    );
  }

  Future<int> count() async {
    Database db = await _database();
    List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM pending_scores',
    );
    return rows.first['total'] as int;
  }

  Future<int> pendingPoints(String uid) async {
    final db = await _database();
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(m.points), 0) AS points FROM pending_scores p '
      'JOIN matches m ON m.id = p.match_id WHERE p.uid = ?',
      [uid],
    );
    return rows.first['points'] as int;
  }

  SoloGameSummary _toSummary(Map<String, Object?> row) {
    return SoloGameSummary(
      gameId: row['id'] as String,
      uid: row['pending_uid'] as String,
      category: row['category'] as String?,
      difficulty: row['difficulty'] as String?,
      points: row['points'] as int,
      correct: row['correct'] as int,
      totalQuestions: row['total_questions'] as int,
      timeMs: row['time_ms'] as int,
      bestStreak: row['best_streak'] as int,
      playedAt: DateTime.fromMillisecondsSinceEpoch(row['played_at'] as int),
    );
  }
}
