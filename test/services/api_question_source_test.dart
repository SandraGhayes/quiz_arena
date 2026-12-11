import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/models/trivia_category.dart';
import 'package:quiz_arena/services/api/api_exceptions.dart';
import 'package:quiz_arena/services/api_question_source.dart';
import 'package:quiz_arena/services/trivia_api.dart';

/// Records what ApiQuestionSource asks for, without any network.
class _FakeTriviaApi extends TriviaApi {
  _FakeTriviaApi({this.error}) : super(Dio());

  final ApiException? error;
  int categoryCalls = 0;
  int? lastAmount;
  int? lastCategoryId;
  String? lastDifficulty;

  @override
  Future<List<TriviaCategory>> getCategories() async {
    categoryCalls++;
    return const [
      TriviaCategory(id: 9, name: 'General Knowledge'),
      TriviaCategory(id: 17, name: 'Science & Nature'),
    ];
  }

  @override
  Future<List<Question>> getQuestions({
    required int amount,
    int? categoryId,
    String? difficulty,
  }) async {
    if (error != null) throw error!;
    lastAmount = amount;
    lastCategoryId = categoryId;
    lastDifficulty = difficulty;
    return [
      Question(
        text: 'Q',
        category: 'General Knowledge',
        difficulty: 'easy',
        correctAnswer: 'A',
        incorrectAnswers: const ['B', 'C', 'D'],
      ),
    ];
  }
}

void main() {
  late _FakeTriviaApi api;
  late ApiQuestionSource source;

  setUp(() {
    api = _FakeTriviaApi();
    source = ApiQuestionSource(api);
  });

  test('maps a category name to its API id', () async {
    final questions = await source.getQuestions(
      amount: 5,
      category: 'Science & Nature',
    );
    expect(api.lastCategoryId, 17);
    expect(questions, hasLength(1));
  });

  test('category names are matched without case', () async {
    await source.getQuestions(amount: 5, category: 'general knowledge');
    expect(api.lastCategoryId, 9);
  });

  test('null, empty or Any sends no category', () async {
    for (final category in [null, '', 'Any']) {
      await source.getQuestions(amount: 5, category: category);
      expect(api.lastCategoryId, isNull);
    }
  });

  test('an unknown category name throws InvalidRequestException', () async {
    await expectLater(
      source.getQuestions(amount: 5, category: 'Cooking'),
      throwsA(
        isA<InvalidRequestException>().having(
          (e) => e.message,
          'message',
          contains('Cooking'),
        ),
      ),
    );
  });

  test('categories are loaded only once', () async {
    await source.getQuestions(amount: 5, category: 'General Knowledge');
    await source.getQuestions(amount: 5, category: 'Science & Nature');
    await source.getCategories();
    expect(api.categoryCalls, 1);
  });

  test('amount is kept between 1 and 50', () async {
    await source.getQuestions(amount: 80);
    expect(api.lastAmount, 50);
    await source.getQuestions(amount: 0);
    expect(api.lastAmount, 1);
  });

  test('difficulty is lowercased, and Any sends none', () async {
    await source.getQuestions(amount: 5, difficulty: 'Hard');
    expect(api.lastDifficulty, 'hard');
    await source.getQuestions(amount: 5, difficulty: 'any');
    expect(api.lastDifficulty, isNull);
  });

  test('API exceptions reach the caller', () async {
    final failing = ApiQuestionSource(
      _FakeTriviaApi(error: const RateLimitException()),
    );
    await expectLater(
      failing.getQuestions(amount: 5),
      throwsA(isA<RateLimitException>()),
    );
  });
}
