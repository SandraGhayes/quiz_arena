import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/api/retry_interceptor.dart';

/// One scripted answer: an HTTP status with a JSON body, or a timeout.
class _Answer {
  const _Answer.json(this.status, [this.body = const {'response_code': 0}])
    : timeout = false;
  const _Answer.timeout() : status = 0, body = const {}, timeout = true;

  final int status;
  final Map<String, dynamic> body;
  final bool timeout;
}

/// Answers requests from a script, in order (the last answer repeats).
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.script);

  final List<_Answer> script;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final answer = script[calls < script.length ? calls : script.length - 1];
    calls++;
    if (answer.timeout) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.receiveTimeout,
      );
    }
    return ResponseBody.fromString(
      jsonEncode(answer.body),
      answer.status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// A clock that only moves when the interceptor "waits", so tests run
/// instantly and can check every wait.
class _FakeClock {
  DateTime time = DateTime(2026, 1, 1);
  final List<Duration> waits = [];

  DateTime now() => time;

  Future<void> wait(Duration d) async {
    waits.add(d);
    time = time.add(d);
  }
}

Dio _dioWith(_FakeAdapter adapter, _FakeClock clock) {
  final dio = Dio(BaseOptions(baseUrl: 'https://opentdb.com'))
    ..httpClientAdapter = adapter;
  dio.interceptors.add(RetryInterceptor(dio, wait: clock.wait, now: clock.now));
  return dio;
}

const _ok = _Answer.json(200);

void main() {
  test('a second quick request waits for the 5 second gap', () async {
    final clock = _FakeClock();
    final dio = _dioWith(_FakeAdapter([_ok]), clock);

    await dio.get('/api.php');
    clock.time = clock.time.add(const Duration(seconds: 1));
    await dio.get('/api.php');

    expect(clock.waits, [const Duration(seconds: 4)]);
  });

  test('a timeout is retried once after 5 seconds', () async {
    final clock = _FakeClock();
    final adapter = _FakeAdapter([const _Answer.timeout(), _ok]);

    final response = await _dioWith(adapter, clock).get('/api.php');

    expect(response.statusCode, 200);
    expect(adapter.calls, 2);
    expect(clock.waits, [const Duration(seconds: 5)]);
  });

  test('three 503s then success wait 5, 10 and 20 seconds', () async {
    final clock = _FakeClock();
    const busy = _Answer.json(503);
    final adapter = _FakeAdapter([busy, busy, busy, _ok]);

    final response = await _dioWith(adapter, clock).get('/api.php');

    expect(response.statusCode, 200);
    expect(adapter.calls, 4);
    expect(clock.waits, const [
      Duration(seconds: 5),
      Duration(seconds: 10),
      Duration(seconds: 20),
    ]);
  });

  test('gives up after 3 retries and the error reaches the caller', () async {
    final clock = _FakeClock();
    final adapter = _FakeAdapter([const _Answer.json(500)]);

    await expectLater(
      _dioWith(adapter, clock).get('/api.php'),
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'status',
          500,
        ),
      ),
    );
    expect(adapter.calls, 4);
  });

  test('a 404 is not retried', () async {
    final clock = _FakeClock();
    final adapter = _FakeAdapter([const _Answer.json(404)]);

    await expectLater(
      _dioWith(adapter, clock).get('/api.php'),
      throwsA(isA<DioException>()),
    );
    expect(adapter.calls, 1);
    expect(clock.waits, isEmpty);
  });

  test('response_code 5 is retried, with HTTP 200 or 429', () async {
    for (final status in [200, 429]) {
      final clock = _FakeClock();
      final adapter = _FakeAdapter([
        _Answer.json(status, const {'response_code': 5}),
        _ok,
      ]);

      final response = await _dioWith(adapter, clock).get('/api.php');

      expect(response.data['response_code'], 0);
      expect(adapter.calls, 2);
      expect(clock.waits, [const Duration(seconds: 5)]);
    }
  });
}
