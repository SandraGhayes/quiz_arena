import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

class LocalDatabase {
  static const String fileName = 'quiz_arena.db';
  static const int version = 2;

  final Future<String> Function() _password;
  Future<Database>? _database;

  LocalDatabase({required this._password});

  Future<Database> get database {
    return _database ??= _open();
  }

  Future<Database> _open() async {
    try {
      String path = join(await getDatabasesPath(), fileName);
      String password = await _password();
      Database db;
      try {
        db = await _openFile(path, password);
      } on DatabaseException catch (error) {
        if (!_isWrongKey(error)) {
          rethrow;
        }
        debugPrint('Local database could not be unlocked, creating a new one');
        await deleteDatabase(path);
        db = await _openFile(path, password);
      }
      debugPrint('Local database opened');
      return db;
    } catch (e) {
      _database = null;
      rethrow;
    }
  }

  Future<Database> _openFile(String path, String password) {
    return openDatabase(
      path,
      password: password,
      version: version,
      onConfigure: configure,
      onCreate: createTables,
      onUpgrade: upgradeTables,
    );
  }

  bool _isWrongKey(DatabaseException error) {
    return error.toString().toLowerCase().contains('file is not a database');
  }

  Future<void> close() async {
    Future<Database>? database = _database;
    _database = null;
    if (database != null) {
      await (await database).close();
      debugPrint('Local database closed');
    }
  }

  static Future<void> configure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  static Future<void> createTables(Database db, int version) async {
    Batch batch = db.batch();
    for (String statement in _createStatements) {
      batch.execute(statement);
    }
    await batch.commit(noResult: true);
  }

  /// Version 2 gives every saved pack an owner, so accounts that share a
  /// phone no longer see each other's packs.
  static Future<void> upgradeTables(Database db, int from, int to) async {
    if (from < 2) {
      await db.execute('ALTER TABLE question_packs ADD COLUMN owner_uid TEXT');
      // A shared pack of your own already says who made it. The others are
      // taken by the next account that opens its packs.
      await db.execute(
        'UPDATE question_packs SET owner_uid = author_uid '
        'WHERE is_downloaded = 0',
      );
      await db.execute('DROP INDEX IF EXISTS idx_question_packs_updated_at');
      await db.execute(_packOwnerIndex);
    }
  }

  static const String _packOwnerIndex = """
    CREATE INDEX idx_question_packs_owner
      ON question_packs (owner_uid, updated_at)
    """;

  static const List<String> _createStatements = [
    """
    CREATE TABLE players (
      uid TEXT PRIMARY KEY,
      nickname TEXT NOT NULL,
      is_guest INTEGER NOT NULL DEFAULT 0,
      total_points INTEGER NOT NULL DEFAULT 0
    )
    """,
    """
    CREATE TABLE categories (
      id INTEGER PRIMARY KEY,
      name TEXT NOT NULL UNIQUE
    )
    """,
    """
    CREATE TABLE cached_questions (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      text TEXT NOT NULL UNIQUE,
      category TEXT NOT NULL,
      difficulty TEXT NOT NULL,
      correct_answer TEXT NOT NULL,
      incorrect_answers TEXT NOT NULL,
      used INTEGER NOT NULL DEFAULT 0,
      fetched_at INTEGER NOT NULL
    )
    """,
    """
    CREATE INDEX idx_cached_questions_category_used
      ON cached_questions (category, used)
    """,
    """
    CREATE TABLE question_packs (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      description TEXT,
      author_uid TEXT,
      author_nickname TEXT,
      is_shared INTEGER NOT NULL DEFAULT 0,
      is_downloaded INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      owner_uid TEXT
    )
    """,
    _packOwnerIndex,
    """
    CREATE TABLE pack_questions (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      pack_id TEXT NOT NULL REFERENCES question_packs (id) ON DELETE CASCADE,
      position INTEGER NOT NULL,
      text TEXT NOT NULL,
      correct_answer TEXT NOT NULL,
      incorrect_answers TEXT NOT NULL,
      UNIQUE (pack_id, position)
    )
    """,
    """
    CREATE TABLE matches (
      id TEXT PRIMARY KEY,
      player_uid TEXT REFERENCES players (uid),
      mode TEXT NOT NULL,
      category TEXT,
      difficulty TEXT,
      pack_id TEXT REFERENCES question_packs (id) ON DELETE SET NULL,
      points INTEGER NOT NULL,
      correct INTEGER NOT NULL,
      total_questions INTEGER NOT NULL,
      time_ms INTEGER NOT NULL,
      best_streak INTEGER NOT NULL,
      played_at INTEGER NOT NULL
    )
    """,
    """
    CREATE INDEX idx_matches_player_played_at
      ON matches (player_uid, played_at)
    """,
    """
    CREATE TABLE match_answers (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      match_id TEXT NOT NULL REFERENCES matches (id) ON DELETE CASCADE,
      question_index INTEGER NOT NULL,
      question_text TEXT NOT NULL,
      chosen_answer TEXT,
      correct_answer TEXT NOT NULL,
      is_correct INTEGER NOT NULL,
      time_ms INTEGER NOT NULL,
      points INTEGER NOT NULL,
      UNIQUE (match_id, question_index)
    )
    """,
    """
    CREATE TABLE pending_scores (
      match_id TEXT PRIMARY KEY REFERENCES matches (id) ON DELETE CASCADE,
      uid TEXT NOT NULL,
      attempts INTEGER NOT NULL DEFAULT 0,
      last_error TEXT,
      created_at INTEGER NOT NULL
    )
    """,
    """
    CREATE INDEX idx_pending_scores_created_at
      ON pending_scores (created_at)
    """,
  ];
}
