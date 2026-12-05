import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/services/question_cache.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/test_database.dart';

Question makeQuestion(
  String text, {
  String category = 'Science',
  String difficulty = 'easy',
}) {
  return Question(
    text: text,
    category: category,
    difficulty: difficulty,
    correctAnswer: 'right',
    incorrectAnswers: ['wrong 1', 'wrong 2', 'wrong 3'],
  );
}

void main() {
  late Database db;
  late QuestionCache cache;

  setUp(() async {
    db = await openTestDatabase();
    cache = QuestionCache(() async => db);
  });

  tearDown(() async {
    await db.close();
  });

  test('saves new questions as unused', () async {
    await cache.saveQuestions([makeQuestion('Q1'), makeQuestion('Q2')]);

    expect(await countCachedQuestions(db), 2);
    expect(await countCachedQuestions(db, used: 0), 2);
  });

  test('does not save the same question twice', () async {
    await cache.saveQuestions([makeQuestion('Q1')]);
    await cache.saveQuestions([makeQuestion('Q1')]);

    expect(await countCachedQuestions(db), 1);
  });

  test('saving again does not reset a used question', () async {
    await cache.saveQuestions([makeQuestion('Q1')]);
    await cache.takeUnused(amount: 1);
    await cache.saveQuestions([makeQuestion('Q1')]);

    expect(await countCachedQuestions(db, used: 1), 1);
  });

  test('loads a question back with all its fields', () async {
    await cache.saveQuestions([
      makeQuestion('Q1', category: 'History', difficulty: 'hard'),
    ]);

    List<Question> questions = await cache.takeUnused(amount: 1);

    expect(questions, hasLength(1));
    expect(questions.first.text, 'Q1');
    expect(questions.first.category, 'History');
    expect(questions.first.difficulty, 'hard');
    expect(questions.first.correctAnswer, 'right');
    expect(questions.first.incorrectAnswers, ['wrong 1', 'wrong 2', 'wrong 3']);
  });

  test('only takes questions of the requested category and difficulty', () async {
    await cache.saveQuestions([
      makeQuestion('Q1', category: 'Science', difficulty: 'easy'),
      makeQuestion('Q2', category: 'Science', difficulty: 'hard'),
      makeQuestion('Q3', category: 'History', difficulty: 'easy'),
    ]);

    List<Question> questions = await cache.takeUnused(
      amount: 10,
      category: 'Science',
      difficulty: 'easy',
    );

    expect(questions.map((q) => q.text), ['Q1']);
  });

  test('marks taken questions as used', () async {
    await cache.saveQuestions([
      makeQuestion('Q1'),
      makeQuestion('Q2'),
      makeQuestion('Q3'),
    ]);

    await cache.takeUnused(amount: 2);

    expect(await countCachedQuestions(db, used: 1), 2);
    expect(await countCachedQuestions(db, used: 0), 1);
  });

  test('does not repeat questions until all of them were used', () async {
    await cache.saveQuestions([
      for (int i = 1; i <= 5; i++) makeQuestion('Q$i'),
    ]);

    List<String> seen = [];
    seen.addAll((await cache.takeUnused(amount: 2)).map((q) => q.text));
    seen.addAll((await cache.takeUnused(amount: 2)).map((q) => q.text));
    seen.addAll((await cache.takeUnused(amount: 1)).map((q) => q.text));

    expect(seen, hasLength(5));
    expect(seen.toSet(), hasLength(5));
  });

  test('starts again when all questions of the category were used', () async {
    await cache.saveQuestions([makeQuestion('Q1'), makeQuestion('Q2')]);
    await cache.takeUnused(amount: 2);

    List<Question> questions = await cache.takeUnused(amount: 2);

    expect(questions.map((q) => q.text).toSet(), {'Q1', 'Q2'});
  });

  test('a reset does not affect other categories', () async {
    await cache.saveQuestions([
      makeQuestion('Q1', category: 'Science'),
      makeQuestion('Q2', category: 'History'),
    ]);
    await cache.takeUnused(amount: 1, category: 'History');

    await cache.takeUnused(amount: 1, category: 'Science');
    await cache.takeUnused(amount: 1, category: 'Science');

    List<Map<String, Object?>> history = await db.query(
      'cached_questions',
      where: 'category = ?',
      whereArgs: ['History'],
    );
    expect(history.single['used'], 1);
  });

  test('fills a request with unused questions first, then without duplicates',
      () async {
    await cache.saveQuestions([
      makeQuestion('Q1'),
      makeQuestion('Q2'),
      makeQuestion('Q3'),
    ]);
    List<String> first = (await cache.takeUnused(amount: 2))
        .map((q) => q.text)
        .toList();
    String leftOver = {'Q1', 'Q2', 'Q3'}.difference(first.toSet()).single;

    List<Question> questions = await cache.takeUnused(amount: 3);

    expect(questions, hasLength(3));
    expect(questions.first.text, leftOver);
    expect(questions.map((q) => q.text).toSet(), hasLength(3));
  });

  test('returns an empty list when nothing is saved', () async {
    expect(await cache.takeUnused(amount: 5), isEmpty);
  });
}
