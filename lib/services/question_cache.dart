import 'dart:convert';

import 'package:sqflite_common/sqlite_api.dart';

import '../models/question.dart';

class QuestionCache {
  static const String table = 'cached_questions';

  final Future<Database> Function() _database;

  QuestionCache(this._database);

  Future<void> saveQuestions(List<Question> questions) async {
    if (questions.isEmpty) {
      return;
    }
    Database db = await _database();
    int now = DateTime.now().millisecondsSinceEpoch;
    Batch batch = db.batch();
    for (Question question in questions) {
      batch.rawInsert(
        'INSERT OR IGNORE INTO $table '
        '(text, category, difficulty, correct_answer, incorrect_answers, used, fetched_at) '
        'VALUES (?, ?, ?, ?, ?, 0, ?)',
        [
          question.text,
          question.category,
          question.difficulty,
          question.correctAnswer,
          jsonEncode(question.incorrectAnswers),
          now,
        ],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<List<Question>> takeUnused({
    required int amount,
    String? category,
    String? difficulty,
  }) async {
    Database db = await _database();
    return db.transaction((txn) async {
      List<Map<String, Object?>> rows = await _selectUnused(
        txn,
        amount: amount,
        category: category,
        difficulty: difficulty,
        excludeIds: [],
      );

      if (rows.length < amount) {
        await _resetUsed(txn, category: category, difficulty: difficulty);
        List<Map<String, Object?>> moreRows = await _selectUnused(
          txn,
          amount: amount - rows.length,
          category: category,
          difficulty: difficulty,
          excludeIds: rows.map((row) => row['id'] as int).toList(),
        );
        rows = [...rows, ...moreRows];
      }

      List<int> ids = rows.map((row) => row['id'] as int).toList();
      if (ids.isNotEmpty) {
        await txn.update(
          table,
          {'used': 1},
          where: 'id IN (${_placeholders(ids.length)})',
          whereArgs: ids,
        );
      }

      return rows.map(_toQuestion).toList();
    });
  }

  Future<List<Map<String, Object?>>> _selectUnused(
    Transaction txn, {
    required int amount,
    required String? category,
    required String? difficulty,
    required List<int> excludeIds,
  }) {
    List<String> conditions = ['used = 0'];
    List<Object?> args = [];
    _addFilters(conditions, args, category: category, difficulty: difficulty);
    if (excludeIds.isNotEmpty) {
      conditions.add('id NOT IN (${_placeholders(excludeIds.length)})');
      args.addAll(excludeIds);
    }
    return txn.query(
      table,
      where: conditions.join(' AND '),
      whereArgs: args,
      orderBy: 'RANDOM()',
      limit: amount,
    );
  }

  Future<void> _resetUsed(
    Transaction txn, {
    required String? category,
    required String? difficulty,
  }) async {
    List<String> conditions = ['used = 1'];
    List<Object?> args = [];
    _addFilters(conditions, args, category: category, difficulty: difficulty);
    await txn.update(
      table,
      {'used': 0},
      where: conditions.join(' AND '),
      whereArgs: args,
    );
  }

  void _addFilters(
    List<String> conditions,
    List<Object?> args, {
    required String? category,
    required String? difficulty,
  }) {
    if (category != null) {
      conditions.add('category = ?');
      args.add(category);
    }
    if (difficulty != null) {
      conditions.add('difficulty = ?');
      args.add(difficulty);
    }
  }

  String _placeholders(int count) {
    return List.filled(count, '?').join(', ');
  }

  Question _toQuestion(Map<String, Object?> row) {
    return Question(
      text: row['text'] as String,
      category: row['category'] as String,
      difficulty: row['difficulty'] as String,
      correctAnswer: row['correct_answer'] as String,
      incorrectAnswers: List<String>.from(
        jsonDecode(row['incorrect_answers'] as String) as List,
      ),
    );
  }
}
