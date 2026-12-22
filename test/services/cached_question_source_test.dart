import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/services/api/api_exceptions.dart';
import 'package:quiz_arena/services/cached_question_source.dart';
import 'package:quiz_arena/services/question_cache.dart';
import 'package:quiz_arena/services/question_source.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/test_database.dart';

class FakeQuestionSource implements QuestionSource {
  List<Question> questions;
  bool offline = false;
  Object? error;

  FakeQuestionSource(this.questions);

  @override
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  }) async {
    if (offline) {
      throw const NoInternetException();
    }
    Object? failure = error;
    if (failure != null) {
      throw failure;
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

  for (Object error in [
    const RequestTimeoutException(),
    const ServerException(),
  ]) {
    test('uses saved questions after a ${error.runtimeType}', () async {
      await source.getQuestions(amount: 5);
      inner.error = error;

      List<Question> questions = await source.getQuestions(amount: 3);

      expect(questions, hasLength(3));
      expect(await countCachedQuestions(db, used: 1), 3);
    });

    test('shows the ${error.runtimeType} when nothing is saved', () async {
      inner.error = error;

      await expectLater(
        source.getQuestions(amount: 3),
        throwsA(same(error)),
      );
    });
  }

  for (Object error in [
    const NotEnoughQuestionsException(),
    const InvalidRequestException(),
    const TokenException(),
    const RateLimitException(),
    const FormatException('Bad JSON'),
  ]) {
    test('an online ${error.runtimeType} is shown, not hidden by the cache',
        () async {
      await source.getQuestions(amount: 5);
      inner.error = error;

      await expectLater(
        source.getQuestions(amount: 3),
        throwsA(same(error)),
      );
      expect(await countCachedQuestions(db, used: 1), 0);
    });
  }

  test('decides which errors allow offline play', () {
    expect(
      CachedQuestionSource.canPlayOffline(const NoInternetException()),
      isTrue,
    );
    expect(
      CachedQuestionSource.canPlayOffline(const RequestTimeoutException()),
      isTrue,
    );
    expect(CachedQuestionSource.canPlayOffline(const ServerException()), isTrue);
    expect(
      CachedQuestionSource.canPlayOffline(const RateLimitException()),
      isFalse,
    );
    expect(
      CachedQuestionSource.canPlayOffline(const NotEnoughQuestionsException()),
      isFalse,
    );
    expect(CachedQuestionSource.canPlayOffline(Exception('other')), isFalse);
  });
}
