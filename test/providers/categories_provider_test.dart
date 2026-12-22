import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/trivia_category.dart';
import 'package:quiz_arena/providers/categories_provider.dart';
import 'package:quiz_arena/services/api/api_exceptions.dart';
import 'package:quiz_arena/services/api_question_source.dart';
import 'package:quiz_arena/services/trivia_api.dart';

/// Each load waits until the test completes [answer].
class _FakeSource extends ApiQuestionSource {
  _FakeSource() : super(TriviaApi(Dio()));

  Completer<List<TriviaCategory>> answer = Completer();
  int calls = 0;

  @override
  Future<List<TriviaCategory>> getCategories() {
    calls++;
    return answer.future;
  }
}

const List<TriviaCategory> _categories = [
  TriviaCategory(id: 9, name: 'General Knowledge'),
  TriviaCategory(id: 25, name: 'Art'),
];

void main() {
  late _FakeSource source;
  late CategoriesProvider provider;

  /// What a screen saw at every notification.
  late List<({bool isLoading, String? error, int count})> seen;

  setUp(() {
    source = _FakeSource();
    provider = CategoriesProvider(source);
    seen = [];
    provider.addListener(() {
      seen.add((
        isLoading: provider.isLoading,
        error: provider.error,
        count: provider.categories.length,
      ));
    });
  });

  test('does nothing before load is called', () {
    expect(provider.isLoading, isFalse);
    expect(provider.categories, isEmpty);
    expect(provider.error, isNull);
    expect(source.calls, 0);
    provider.dispose();
  });

  test('shows loading, then the categories', () async {
    Future<void> loading = provider.load();
    expect(seen, [(isLoading: true, error: null, count: 0)]);

    source.answer.complete(_categories);
    await loading;

    expect(provider.categories, _categories);
    expect(seen, [
      (isLoading: true, error: null, count: 0),
      (isLoading: false, error: null, count: 2),
    ]);
    provider.dispose();
  });

  test('an empty list is not an error', () async {
    source.answer.complete([]);
    await provider.load();

    expect(provider.isLoading, isFalse);
    expect(provider.categories, isEmpty);
    expect(provider.error, isNull);
    provider.dispose();
  });

  test('an API error shows its own message', () async {
    Future<void> loading = provider.load();
    source.answer.completeError(const NoInternetException());
    await loading;

    expect(provider.error, const NoInternetException().message);
    expect(provider.isLoading, isFalse);
    expect(provider.categories, isEmpty);
    provider.dispose();
  });

  test('an unexpected error shows a general message', () async {
    Future<void> loading = provider.load();
    source.answer.completeError(StateError('broken'));
    await loading;

    expect(provider.error, 'Could not load the categories.');
    expect(provider.isLoading, isFalse);
    provider.dispose();
  });

  test('trying again clears the error and loads the categories', () async {
    Future<void> loading = provider.load();
    source.answer.completeError(const NoInternetException());
    await loading;
    seen.clear();

    source.answer = Completer();
    loading = provider.load();
    expect(seen, [(isLoading: true, error: null, count: 0)]);
    source.answer.complete(_categories);
    await loading;

    expect(source.calls, 2);
    expect(seen.last, (isLoading: false, error: null, count: 2));
    provider.dispose();
  });

  test('closing the screen while loading is safe', () async {
    Future<void> loading = provider.load();
    provider.dispose();
    source.answer.complete(_categories);

    await expectLater(loading, completes);
    expect(seen, hasLength(1));
  });

  test('closing the screen before a load fails is safe', () async {
    Future<void> loading = provider.load();
    provider.dispose();
    source.answer.completeError(const NoInternetException());

    await expectLater(loading, completes);
    expect(seen, hasLength(1));
  });
}
