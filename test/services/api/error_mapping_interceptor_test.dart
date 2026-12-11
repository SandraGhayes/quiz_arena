import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/api/api_exceptions.dart';
import 'package:quiz_arena/services/api/error_mapping_interceptor.dart';
import 'package:quiz_arena/services/trivia_api.dart';

/// Fake network that either answers with [body] and [status],
/// or throws a DioException of [errorType].
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter({this.body = const {}, this.status = 200, this.errorType});

  final Map<String, dynamic> body;
  final int status;
  final DioExceptionType? errorType;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (errorType != null) {
      throw DioException(requestOptions: options, type: errorType!);
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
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
    ..httpClientAdapter = adapter
    ..interceptors.add(ErrorMappingInterceptor());
  return TriviaApi(dio);
}

Map<String, dynamic> _codeBody(int code) => {
  'response_code': code,
  'results': [],
};

void main() {
  test('response_code 1 becomes NotEnoughQuestionsException', () async {
    final api = _apiWith(_FakeAdapter(body: _codeBody(1)));
    await expectLater(
      api.getQuestions(amount: 50),
      throwsA(
        isA<NotEnoughQuestionsException>().having(
          (e) => e.message,
          'message',
          contains('not enough questions'),
        ),
      ),
    );
  });

  test('response_code 2 becomes InvalidRequestException', () async {
    final api = _apiWith(_FakeAdapter(body: _codeBody(2)));
    await expectLater(
      api.getQuestions(amount: 10),
      throwsA(isA<InvalidRequestException>()),
    );
  });

  test('response_code 5 becomes RateLimitException', () async {
    final api = _apiWith(_FakeAdapter(body: _codeBody(5)));
    await expectLater(
      api.getQuestions(amount: 10),
      throwsA(
        isA<RateLimitException>().having(
          (e) => e.message,
          'message',
          'Too many requests. Please wait a few seconds and try again.',
        ),
      ),
    );
  });

  test('a timeout becomes RequestTimeoutException', () async {
    final api = _apiWith(
      _FakeAdapter(errorType: DioExceptionType.receiveTimeout),
    );
    await expectLater(
      api.getQuestions(amount: 10),
      throwsA(isA<RequestTimeoutException>()),
    );
  });

  test('a connection error becomes NoInternetException', () async {
    final api = _apiWith(
      _FakeAdapter(errorType: DioExceptionType.connectionError),
    );
    await expectLater(api.getCategories(), throwsA(isA<NoInternetException>()));
  });

  test('HTTP 500 becomes ServerException', () async {
    final api = _apiWith(_FakeAdapter(status: 500));
    await expectLater(
      api.getQuestions(amount: 10),
      throwsA(isA<ServerException>()),
    );
  });

  test('response_code 0 passes through', () async {
    final api = _apiWith(
      _FakeAdapter(
        body: {
          'response_code': 0,
          'results': [
            {
              'type': 'multiple',
              'difficulty': 'easy',
              'category': 'Art',
              'question': 'Q',
              'correct_answer': 'A',
              'incorrect_answers': ['B', 'C', 'D'],
            },
          ],
        },
      ),
    );
    final questions = await api.getQuestions(amount: 1);
    expect(questions, hasLength(1));
  });
}
