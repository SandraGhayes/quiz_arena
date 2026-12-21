import 'dart:convert';
import 'dart:math';

import 'package:sqflite_common/sqlite_api.dart';

import '../models/question_pack.dart';
import '../utils/pack_validator.dart';

class PackValidationException implements Exception {
  final List<String> errors;

  PackValidationException(this.errors);

  @override
  String toString() => errors.join('\n');
}

class PackRepository {
  static const String packsTable = 'question_packs';
  static const String questionsTable = 'pack_questions';
  static const String _idCharacters =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

  final Future<Database> Function() _database;
  final DateTime Function() _now;
  final String Function() _newId;

  PackRepository(
    this._database, {
    DateTime Function()? now,
    String Function()? newId,
  }) : _now = now ?? DateTime.now,
       _newId = newId ?? generateId;

  Future<QuestionPack> createPack({
    required String title,
    String? description,
    required List<PackQuestion> questions,
    String? authorUid,
    String? authorNickname,
    String? ownerUid,
  }) async {
    DateTime now = _now();
    QuestionPack pack = _clean(
      QuestionPack(
        id: _newId(),
        title: title,
        description: description,
        authorUid: authorUid,
        authorNickname: authorNickname,
        createdAt: now,
        updatedAt: now,
        questions: questions,
      ),
    );
    _checkValid(pack);

    Database db = await _database();
    await db.transaction((txn) async {
      await txn.insert(packsTable, {..._packRow(pack), 'owner_uid': ownerUid});
      await _insertQuestions(txn, pack);
    });
    return pack;
  }

  Future<QuestionPack> updatePack(QuestionPack pack) async {
    if (!pack.canEdit) {
      throw StateError('Downloaded packs cannot be edited.');
    }
    QuestionPack updated = _clean(pack.copyWith(updatedAt: _now()));
    _checkValid(updated);

    Database db = await _database();
    await db.transaction((txn) async {
      int changed = await txn.update(
        packsTable,
        {
          'title': updated.title,
          'description': updated.description,
          'updated_at': updated.updatedAt.millisecondsSinceEpoch,
        },
        where: 'id = ? AND is_downloaded = 0',
        whereArgs: [updated.id],
      );
      if (changed == 0) {
        throw StateError(
          'Pack ${updated.id} does not exist or cannot be edited.',
        );
      }
      await txn.delete(
        questionsTable,
        where: 'pack_id = ?',
        whereArgs: [updated.id],
      );
      await _insertQuestions(txn, updated);
    });
    return updated;
  }

  Future<void> markShared(
    String id, {
    required bool shared,
    String? authorUid,
    String? authorNickname,
  }) async {
    Map<String, Object?> values = {'is_shared': shared ? 1 : 0};
    if (authorUid != null) {
      values['author_uid'] = authorUid;
    }
    if (authorNickname != null) {
      values['author_nickname'] = authorNickname;
    }
    Database db = await _database();
    int changed = await db.update(
      packsTable,
      values,
      where: 'id = ? AND is_downloaded = 0',
      whereArgs: [id],
    );
    if (changed == 0) {
      throw StateError('Pack $id does not exist or is not your own pack.');
    }
  }

  /// Saves a copy of a shared pack for [ownerUid]. Another account on this
  /// phone may already have the same pack, so the copy then gets its own id.
  Future<QuestionPack> saveDownloadedPack(
    QuestionPack shared, {
    String? ownerUid,
  }) async {
    QuestionPack pack = _clean(
      QuestionPack(
        id: shared.id,
        title: shared.title,
        description: shared.description,
        authorUid: shared.authorUid,
        authorNickname: shared.authorNickname,
        isShared: false,
        isDownloaded: true,
        createdAt: shared.createdAt,
        updatedAt: _now(),
        questions: shared.questions,
      ),
    );
    _checkValid(pack);

    Database db = await _database();
    await db.transaction((txn) async {
      String id = await _downloadId(txn, pack.id, ownerUid);
      pack = pack.withId(id);
      await txn.delete(packsTable, where: 'id = ?', whereArgs: [id]);
      await txn.insert(packsTable, {..._packRow(pack), 'owner_uid': ownerUid});
      await _insertQuestions(txn, pack);
    });
    return pack;
  }

  Future<String> _downloadId(
    Transaction txn,
    String sharedId,
    String? ownerUid,
  ) async {
    Future<Map<String, Object?>?> row(String id) async {
      List<Map<String, Object?>> rows = await txn.query(
        packsTable,
        columns: ['is_downloaded', 'owner_uid'],
        where: 'id = ?',
        whereArgs: [id],
      );
      return rows.isEmpty ? null : rows.single;
    }

    String copyId = '$sharedId@$ownerUid';
    if (ownerUid != null && await row(copyId) != null) {
      return copyId;
    }
    Map<String, Object?>? existing = await row(sharedId);
    if (existing == null) {
      return sharedId;
    }
    if (existing['owner_uid'] != ownerUid) {
      return copyId;
    }
    if (existing['is_downloaded'] == 0) {
      throw StateError('This pack is already on this phone as your own pack.');
    }
    return sharedId;
  }

  Future<void> deletePack(String id) async {
    Database db = await _database();
    await db.delete(packsTable, where: 'id = ?', whereArgs: [id]);
  }

  Future<QuestionPack?> getPack(String id) async {
    Database db = await _database();
    List<Map<String, Object?>> packRows = await db.query(
      packsTable,
      where: 'id = ?',
      whereArgs: [id],
    );
    if (packRows.isEmpty) {
      return null;
    }
    List<Map<String, Object?>> questionRows = await db.query(
      questionsTable,
      where: 'pack_id = ?',
      whereArgs: [id],
      orderBy: 'position',
    );
    return _toPack(packRows.single, questionRows.map(_toQuestion).toList());
  }

  /// The packs of one account (or guest) on this phone.
  Future<List<QuestionPack>> listPacks({String? ownerUid}) async {
    Database db = await _database();
    if (ownerUid != null) {
      // Packs saved before packs had an owner.
      await db.update(packsTable, {
        'owner_uid': ownerUid,
      }, where: 'owner_uid IS NULL');
    }
    List<Map<String, Object?>> packRows = await db.query(
      packsTable,
      where: ownerUid == null ? 'owner_uid IS NULL' : 'owner_uid = ?',
      whereArgs: ownerUid == null ? null : [ownerUid],
      orderBy: 'updated_at DESC',
    );
    List<Map<String, Object?>> questionRows = await db.query(
      questionsTable,
      orderBy: 'pack_id, position',
    );

    Map<String, List<PackQuestion>> questionsByPack = {};
    for (Map<String, Object?> row in questionRows) {
      questionsByPack
          .putIfAbsent(row['pack_id'] as String, () => [])
          .add(_toQuestion(row));
    }

    return packRows
        .map((row) => _toPack(row, questionsByPack[row['id']] ?? []))
        .toList();
  }

  static String generateId() {
    Random random = Random.secure();
    return String.fromCharCodes(
      List<int>.generate(
        20,
        (_) => _idCharacters.codeUnitAt(random.nextInt(_idCharacters.length)),
      ),
    );
  }

  QuestionPack _clean(QuestionPack pack) {
    String? description = pack.description?.trim();
    return QuestionPack(
      id: pack.id,
      title: pack.title.trim(),
      description: (description == null || description.isEmpty)
          ? null
          : description,
      authorUid: pack.authorUid,
      authorNickname: pack.authorNickname,
      isShared: pack.isShared,
      isDownloaded: pack.isDownloaded,
      createdAt: pack.createdAt,
      updatedAt: pack.updatedAt,
      questions: pack.questions.map((question) => question.trimmed()).toList(),
    );
  }

  void _checkValid(QuestionPack pack) {
    List<String> errors = PackValidator.validatePack(pack);
    if (errors.isNotEmpty) {
      throw PackValidationException(errors);
    }
  }

  Future<void> _insertQuestions(Transaction txn, QuestionPack pack) async {
    Batch batch = txn.batch();
    for (int i = 0; i < pack.questions.length; i++) {
      PackQuestion question = pack.questions[i];
      batch.insert(questionsTable, {
        'pack_id': pack.id,
        'position': i,
        'text': question.text,
        'correct_answer': question.correctAnswer,
        'incorrect_answers': jsonEncode(question.incorrectAnswers),
      });
    }
    await batch.commit(noResult: true);
  }

  Map<String, Object?> _packRow(QuestionPack pack) {
    return {
      'id': pack.id,
      'title': pack.title,
      'description': pack.description,
      'author_uid': pack.authorUid,
      'author_nickname': pack.authorNickname,
      'is_shared': pack.isShared ? 1 : 0,
      'is_downloaded': pack.isDownloaded ? 1 : 0,
      'created_at': pack.createdAt.millisecondsSinceEpoch,
      'updated_at': pack.updatedAt.millisecondsSinceEpoch,
    };
  }

  QuestionPack _toPack(Map<String, Object?> row, List<PackQuestion> questions) {
    return QuestionPack(
      id: row['id'] as String,
      title: row['title'] as String,
      description: row['description'] as String?,
      authorUid: row['author_uid'] as String?,
      authorNickname: row['author_nickname'] as String?,
      isShared: row['is_shared'] == 1,
      isDownloaded: row['is_downloaded'] == 1,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at'] as int),
      questions: questions,
    );
  }

  PackQuestion _toQuestion(Map<String, Object?> row) {
    return PackQuestion(
      text: row['text'] as String,
      correctAnswer: row['correct_answer'] as String,
      incorrectAnswers: List<String>.from(
        jsonDecode(row['incorrect_answers'] as String) as List,
      ),
    );
  }
}
