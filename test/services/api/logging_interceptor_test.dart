import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/config/app_config.dart';
import 'package:quiz_arena/services/api/api_client.dart';
import 'package:quiz_arena/services/api/logging_interceptor.dart';

// The build type is fixed when the app is compiled, so the two build tests
// at the end can't both run at once. The production one needs:
//   flutter test --dart-define=ENV=prod
//       test/services/api/logging_interceptor_test.dart

/// Answers every request with [status], or fails with [error].
class _FakeAdapter implements HttpClientAdapter {
  int status = 200;
  DioExceptionType? error;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    DioExceptionType? type = error;
    if (type != null) {
      throw DioException(requestOptions: options, type: type);
    }
    return ResponseBody.fromString(
      jsonEncode({'trivia_categories': <Object>[]}),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  const String url = 'https://trivia.test/api.php?amount=5';

  late _FakeAdapter adapter;
  late List<String> logs;
  late DebugPrintCallback originalDebugPrint;

  setUp(() {
    adapter = _FakeAdapter();
    logs = [];
    originalDebugPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) => logs.add(message ?? '');
  });

  tearDown(() {
    debugPrint = originalDebugPrint;
  });

  Dio createDio() {
    return Dio(BaseOptions(baseUrl: 'https://trivia.test'))
      ..httpClientAdapter = adapter
      ..interceptors.add(LoggingInterceptor());
  }

  test('logs the request, then the status and the time taken', () async {
    Response<dynamic> response = await createDio().get(
      '/api.php',
      queryParameters: {'amount': 5},
    );

    expect(logs, hasLength(2));
    expect(logs[0], '--> GET $url');
    expect(
      logs[1],
      matches(RegExp('^<-- 200 ${RegExp.escape(url)} \\(\\d+ ms\\)\$')),
    );
    // Logging must not stop or change the answer.
    expect(adapter.requests.single.uri.toString(), url);
    expect(response.statusCode, 200);
    expect(response.data, {'trivia_categories': <Object>[]});
  });

  test('logs the method of the request', () async {
    await createDio().post('/save', data: {'a': 1});

    expect(logs.first, '--> POST https://trivia.test/save');
    expect(adapter.requests.single.data, {'a': 1});
  });

  test('logs the type of a connection error and passes it on', () async {
    adapter.error = DioExceptionType.connectionTimeout;

    await expectLater(
      createDio().get('/api.php', queryParameters: {'amount': 5}),
      throwsA(
        isA<DioException>().having(
          (e) => e.type,
          'type',
          DioExceptionType.connectionTimeout,
        ),
      ),
    );

    expect(logs, ['--> GET $url', '<-- ERROR connectionTimeout $url']);
  });

  test('logs a server error and passes it on', () async {
    adapter.status = 500;

    await expectLater(
      createDio().get('/api.php', queryParameters: {'amount': 5}),
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'status',
          500,
        ),
      ),
    );

    expect(logs, ['--> GET $url', '<-- ERROR badResponse $url']);
  });

  group('ApiClient', () {
    Future<Dio> loadCategories() async {
      Dio dio = ApiClient.create(adapter: adapter, wait: (_) async {});
      await dio.get('/api_category.php');
      expect(adapter.requests, hasLength(1));
      return dio;
    }

    test('logs requests in a development build', () async {
      Dio dio = await loadCategories();

      expect(dio.interceptors.whereType<LoggingInterceptor>(), hasLength(1));
      expect(logs.first, '--> GET ${AppConfig.baseUrl}/api_category.php');
      expect(logs.last, startsWith('<-- 200 '));
    }, skip: AppConfig.isDev ? false : 'Only for development builds');

    test('logs nothing in a production build', () async {
      Dio dio = await loadCategories();

      expect(dio.interceptors.whereType<LoggingInterceptor>(), isEmpty);
      expect(logs, isEmpty);
    }, skip: AppConfig.isDev ? 'Needs --dart-define=ENV=prod' : false);
  });
}
