import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/config/app_config.dart';
import 'package:quiz_arena/services/api/api_client.dart';
import 'package:quiz_arena/services/api/api_exceptions.dart';
import 'package:quiz_arena/services/api/error_mapping_interceptor.dart';
import 'package:quiz_arena/services/api/logging_interceptor.dart';
import 'package:quiz_arena/services/api/retry_interceptor.dart';
import 'package:quiz_arena/services/api/token_interceptor.dart';
import 'package:quiz_arena/services/trivia_api.dart';

/// Fake Open Trivia server: answers by path and records requests.
class _FakeServer implements HttpClientAdapter {
  _FakeServer({this.questionCode = 0});

  final int questionCode;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final Map<String, dynamic> body = switch (options.path) {
      '/api_token.php' => {'response_code': 0, 'token': 'abc'},
      '/api_category.php' => {
        'trivia_categories': [
          {'id': 9, 'name': 'General Knowledge'},
        ],
      },
      _ => {
        'response_code': questionCode,
        'results': questionCode != 0
            ? []
            : [
                {
                  'type': 'multiple',
                  'difficulty': 'easy',
                  'category': 'Art',
                  'question': 'Q%3F',
                  'correct_answer': 'A',
                  'incorrect_answers': ['B', 'C', 'D'],
                },
              ],
      },
    };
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

Future<void> _noWait(Duration _) async {}

void main() {
  test('uses the AppConfig base URL, timeouts and headers', () {
    final dio = ApiClient.create();

    expect(dio.options.baseUrl, AppConfig.baseUrl);
    expect(dio.options.connectTimeout, AppConfig.connectTimeout);
    expect(dio.options.receiveTimeout, AppConfig.receiveTimeout);
    expect(dio.options.headers['Accept'], 'application/json');
    expect(dio.options.responseType, ResponseType.json);
  });

  test('adds the interceptors in the documented order', () {
    final dio = ApiClient.create();

    // Dio also keeps a built-in interceptor of its own at the start of the
    // list; only look at ours.
    const ourTypes = {
      LoggingInterceptor,
      TokenInterceptor,
      RetryInterceptor,
      ErrorMappingInterceptor,
    };
    final ours = dio.interceptors
        .map((i) => i.runtimeType)
        .where(ourTypes.contains)
        .toList();

    expect(ours, [
      // Tests run without --dart-define, so this is a dev build.
      if (AppConfig.isDev) LoggingInterceptor,
      TokenInterceptor,
      RetryInterceptor,
      ErrorMappingInterceptor,
    ]);
    expect(AppConfig.isDev, isTrue);
  });

  group('full stack with a fake server', () {
    test('loads categories', () async {
      final server = _FakeServer();
      final api = TriviaApi(ApiClient.create(adapter: server, wait: _noWait));

      final categories = await api.getCategories();

      expect(categories.single.name, 'General Knowledge');
    });

    test('loads questions with a session token', () async {
      final server = _FakeServer();
      final api = TriviaApi(ApiClient.create(adapter: server, wait: _noWait));

      final questions = await api.getQuestions(amount: 1);

      expect(questions.single.text, 'Q?');
      final questionRequest = server.requests.lastWhere(
        (r) => r.path == '/api.php',
      );
      expect(questionRequest.queryParameters['token'], 'abc');
    });

    test('response_code 1 surfaces as NotEnoughQuestionsException', () async {
      final server = _FakeServer(questionCode: 1);
      final api = TriviaApi(ApiClient.create(adapter: server, wait: _noWait));

      await expectLater(
        api.getQuestions(amount: 50),
        throwsA(isA<NotEnoughQuestionsException>()),
      );
    });
  });
}
