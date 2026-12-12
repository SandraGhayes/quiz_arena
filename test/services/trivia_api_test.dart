import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/trivia_api.dart';

/// Stands in for the network: remembers the last request and answers
/// with canned JSON.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.body);

  final Map<String, dynamic> body;
  RequestOptions? lastRequest;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

TriviaApi _apiWith(_FakeAdapter adapter) {
  final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'))
    ..httpClientAdapter = adapter;
  return TriviaApi(dio);
}

void main() {
  test('getCategories reads trivia_categories', () async {
    final adapter = _FakeAdapter({
      'trivia_categories': [
        {'id': 9, 'name': 'General Knowledge'},
        {'id': 21, 'name': 'Sports'},
      ],
    });

    final categories = await _apiWith(adapter).getCategories();

    expect(adapter.lastRequest!.path, '/api_category.php');
    expect(categories, hasLength(2));
    expect(categories.first.id, 9);
    expect(categories.last.name, 'Sports');
  });

  group('getQuestions', () {
    final body = {
      'response_code': 0,
      'results': [
        {
          'type': 'multiple',
          'difficulty': 'hard',
          'category': 'Science%20%26%20Nature',
          'question': 'What%20is%20H2O%3F',
          'correct_answer': 'Water',
          'incorrect_answers': ['Salt', 'Air', 'Fire'],
        },
      ],
    };

    test('sends amount, type and encode, and parses results', () async {
      final adapter = _FakeAdapter(body);

      final questions = await _apiWith(adapter).getQuestions(amount: 10);

      final request = adapter.lastRequest!;
      expect(request.path, '/api.php');
      expect(request.queryParameters, {
        'amount': 10,
        'type': 'multiple',
        'encode': 'url3986',
      });
      expect(questions, hasLength(1));
      expect(questions.first.text, 'What is H2O?');
      expect(questions.first.category, 'Science & Nature');
      expect(questions.first.isCorrect('Water'), isTrue);
    });

    test('adds category and difficulty only when given', () async {
      final adapter = _FakeAdapter(body);

      await _apiWith(adapter)
          .getQuestions(amount: 5, categoryId: 17, difficulty: 'hard');

      expect(adapter.lastRequest!.queryParameters['category'], 17);
      expect(adapter.lastRequest!.queryParameters['difficulty'], 'hard');
    });
  });
}
