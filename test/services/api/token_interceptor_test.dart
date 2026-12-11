import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/api/api_exceptions.dart';
import 'package:quiz_arena/services/api/error_mapping_interceptor.dart';
import 'package:quiz_arena/services/api/token_interceptor.dart';
import 'package:quiz_arena/services/trivia_api.dart';

/// Fake network: records every request and answers by path.
/// api.php answers are taken from [questionCodes] in order
/// (the last one repeats).
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter({this.questionCodes = const [0]});

  final List<int> questionCodes;
  final List<RequestOptions> requests = [];
  int _tokenCount = 0;
  int _questionCount = 0;

  List<RequestOptions> forPath(String path) =>
      requests.where((r) => r.path == path).toList();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    Map<String, dynamic> body;
    if (options.path == '/api_token.php') {
      _tokenCount++;
      body = {'response_code': 0, 'token': 'token$_tokenCount'};
    } else if (options.path == '/api.php') {
      final i = _questionCount < questionCodes.length
          ? _questionCount
          : questionCodes.length - 1;
      _questionCount++;
      final code = questionCodes[i];
      body = {
        'response_code': code,
        'results': code == 0
            ? [
                {
                  'type': 'multiple',
                  'difficulty': 'easy',
                  'category': 'General%20Knowledge',
                  'question': 'Q%3F',
                  'correct_answer': 'A',
                  'incorrect_answers': ['B', 'C', 'D'],
                },
              ]
            : [],
      };
    } else {
      body = {
        'trivia_categories': [
          {'id': 9, 'name': 'General Knowledge'},
        ],
      };
    }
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

Dio _dioWith(_FakeAdapter adapter) {
  final tokenDio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'))
    ..httpClientAdapter = adapter;
  final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'))
    ..httpClientAdapter = adapter;
  dio.interceptors.add(TokenInterceptor(dio, tokenDio: tokenDio));
  return dio;
}

void main() {
  test('requests a token once and adds it to question requests', () async {
    final adapter = _FakeAdapter();
    final api = TriviaApi(_dioWith(adapter));

    await api.getQuestions(amount: 1);
    await api.getQuestions(amount: 1);

    expect(adapter.forPath('/api_token.php'), hasLength(1));
    final questionRequests = adapter.forPath('/api.php');
    expect(questionRequests, hasLength(2));
    for (final r in questionRequests) {
      expect(r.queryParameters['token'], 'token1');
    }
  });

  test('category requests get no token', () async {
    final adapter = _FakeAdapter();

    await TriviaApi(_dioWith(adapter)).getCategories();

    expect(adapter.forPath('/api_token.php'), isEmpty);
    expect(
      adapter.forPath('/api_category.php').single.queryParameters,
      isNot(contains('token')),
    );
  });

  for (final code in [3, 4]) {
    test('response_code $code gets a new token and replays once', () async {
      final adapter = _FakeAdapter(questionCodes: [code, 0]);

      final questions = await TriviaApi(_dioWith(adapter))
          .getQuestions(amount: 1);

      expect(questions, hasLength(1));
      expect(adapter.forPath('/api_token.php'), hasLength(2));
      final questionRequests = adapter.forPath('/api.php');
      expect(questionRequests, hasLength(2));
      expect(questionRequests.last.queryParameters['token'], 'token2');
    });
  }

  test('does not loop when the replay also returns 4', () async {
    final adapter = _FakeAdapter(questionCodes: [4, 4]);
    final dio = _dioWith(adapter);

    final response = await dio.get('/api.php', queryParameters: {'amount': 1});

    expect(response.data['response_code'], 4);
    expect(adapter.forPath('/api.php'), hasLength(2));
    expect(adapter.forPath('/api_token.php'), hasLength(2));
  });

  test('with ErrorMappingInterceptor after it, a second 4 is a '
      'TokenException', () async {
    final adapter = _FakeAdapter(questionCodes: [4, 4]);
    final dio = _dioWith(adapter)..interceptors.add(ErrorMappingInterceptor());

    await expectLater(
      TriviaApi(dio).getQuestions(amount: 1),
      throwsA(isA<TokenException>()),
    );
    expect(adapter.forPath('/api.php'), hasLength(2));
  });

  test(
    'with ErrorMappingInterceptor after it, a 3 is still recovered',
    () async {
      final adapter = _FakeAdapter(questionCodes: [3, 0]);
      final dio = _dioWith(adapter)
        ..interceptors.add(ErrorMappingInterceptor());

      final questions = await TriviaApi(dio).getQuestions(amount: 1);

      expect(questions, hasLength(1));
    },
  );
}
