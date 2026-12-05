import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/services/cached_question_source.dart';
import 'package:quiz_arena/services/question_cache.dart';
import 'package:quiz_arena/services/question_source.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/test_database.dart';

class FakeQuestionSource implements QuestionSource {
  List<Question> questions;
  bool offline = false;

  FakeQuestionSource(this.questions);

  @override
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  }) async {
    if (offline) {
      throw Exception('No internet connection');
    }
    return questions.take(amount).toList();
  }
}

List<Question> makeQuestions(int count) {
  return [
    for (int i = 1; i <= count; i++)
      Question(
        text: 'Q$i',
        category: 'Science',
        difficulty: 'easy',
        correctAnswer: 'right',
        incorrectAnswers: ['wrong 1', 'wrong 2', 'wrong 3'],
      ),
  ];
}

void main() {
  late Database db;
  late FakeQuestionSource inner;
  late CachedQuestionSource source;

  setUp(() async {
    db = await openTestDatabase();
    inner = FakeQuestionSource(makeQuestions(5));
    source = CachedQuestionSource(
      inner: inner,
      cache: QuestionCache(() async => db),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('online: returns the questions from the inner source', () async {
    List<Question> questions = await source.getQuestions(amount: 3);

    expect(questions.map((q) => q.text), ['Q1', 'Q2', 'Q3']);
  });

  test('online: saves the questions as unused', () async {
    await source.getQuestions(amount: 3);

    expect(await countCachedQuestions(db), 3);
    expect(await countCachedQuestions(db, used: 0), 3);
  });

  test('offline: plays saved questions and marks them as used', () async {
    await source.getQuestions(amount: 5);
    inner.offline = true;

    List<Question> questions = await source.getQuestions(amount: 3);

    expect(questions, hasLength(3));
    expect(await countCachedQuestions(db, used: 1), 3);
  });

  test('offline: two games in a row do not repeat questions', () async {
    await source.getQuestions(amount: 5);
    inner.offline = true;

    List<Question> first = await source.getQuestions(amount: 2);
    List<Question> second = await source.getQuestions(amount: 2);

    Set<String> seen = {...first.map((q) => q.text), ...second.map((q) => q.text)};
    expect(seen, hasLength(4));
  });

  test('offline with nothing saved: throws a clear error', () async {
    inner.offline = true;

    await expectLater(
      source.getQuestions(amount: 3),
      throwsA(isA<OfflineQuestionsException>()),
    );
  });
}
