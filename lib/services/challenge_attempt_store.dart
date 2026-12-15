import 'package:sqflite_common/sqlite_api.dart';

import '../models/challenge_attempt.dart';
import '../models/player.dart';
import '../models/question.dart';
import 'pending_score_store.dart';

/// Keeps challenge attempts in the local SQLite database.
///
/// It uses the same tables as the solo offline scores: the attempt is a
/// row in `matches` (mode "challenge"), every answer is a row in
/// `match_answers`, and a row in `pending_scores` means "not uploaded yet".
class ChallengeAttemptStore {
  static const String challengeMode = 'challenge';

  final Future<Database> Function() _database;

  ChallengeAttemptStore(this._database);

  /// Saves (or updates) the attempt and its answers so far, and marks it
  /// as waiting to be uploaded.
  Future<void> save(
    ChallengeAttempt attempt,
    List<Question> questions,
    List<PlayerAnswer> answers,
  ) async {
    Database db = await _database();
    int now = DateTime.now().millisecondsSinceEpoch;

    await db.transaction((txn) async {
      await txn.rawInsert(
        'INSERT OR IGNORE INTO players (uid, nickname) VALUES (?, ?)',
        [attempt.uid, PendingScoreStore.placeholderNickname],
      );

      Map<String, Object?> match = {
        'player_uid': attempt.uid,
        'mode': challengeMode,
        'category': attempt.category,
        'difficulty': attempt.difficulty,
        'points': attempt.points,
        'correct': attempt.correct,
        'total_questions': attempt.totalQuestions,
        'time_ms': attempt.timeMs,
        'best_streak': attempt.bestStreak,
        'played_at': attempt.playedAt.millisecondsSinceEpoch,
      };
      int updated = await txn.update(
        'matches',
        match,
        where: 'id = ?',
        whereArgs: [attempt.matchId],
      );
      if (updated == 0) {
        match['id'] = attempt.matchId;
        await txn.insert('matches', match);
      }

      await txn.delete(
        'match_answers',
        where: 'match_id = ?',
        whereArgs: [attempt.matchId],
      );
      for (int i = 0; i < answers.length && i < questions.length; i++) {
        await txn.insert('match_answers', {
          'match_id': attempt.matchId,
          'question_index': i,
          'question_text': questions[i].text,
          'chosen_answer': answers[i].answer,
          'correct_answer': questions[i].correctAnswer,
          'is_correct': answers[i].isCorrect ? 1 : 0,
          'time_ms': answers[i].timeMs,
          'points': answers[i].points,
        });
      }

      await txn.rawInsert(
        'INSERT OR IGNORE INTO pending_scores (match_id, uid, created_at) '
        'VALUES (?, ?, ?)',
        [attempt.matchId, attempt.uid, now],
      );
    });
  }

  /// Attempts by [uid] that have not reached Firestore yet, oldest first.
  Future<List<ChallengeAttempt>> pending(String uid) async {
    Database db = await _database();
    List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT m.* FROM pending_scores p '
      'JOIN matches m ON m.id = p.match_id '
      'WHERE m.mode = ? AND p.uid = ? '
      'ORDER BY p.created_at',
      [challengeMode, uid],
    );
    return rows.map((row) => _toAttempt(row, uid)).toList();
  }

  /// The ids of the challenges [uid] has a saved, not yet uploaded attempt
  /// for. These challenges can't be played again.
  Future<Set<String>> pendingChallengeIds(String uid) async {
    List<ChallengeAttempt> attempts = await pending(uid);
    return attempts.map((attempt) => attempt.challengeId).toSet();
  }

  /// Called after the upload worked (or can never work). The match and its
  /// answers stay on the phone for the history screen.
  Future<void> remove(String challengeId, String uid) async {
    Database db = await _database();
    await db.delete(
      'pending_scores',
      where: 'match_id = ?',
      whereArgs: [ChallengeAttempt.matchIdFor(challengeId, uid)],
    );
  }

  ChallengeAttempt _toAttempt(Map<String, Object?> row, String uid) {
    String matchId = row['id'] as String;
    String challengeId = matchId.substring(0, matchId.length - uid.length - 1);
    return ChallengeAttempt(
      challengeId: challengeId,
      uid: uid,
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
