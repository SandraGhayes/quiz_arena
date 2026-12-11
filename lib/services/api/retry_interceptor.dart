import 'package:dio/dio.dart';

/// Keeps us inside Open Trivia's rate limit and retries failed requests.
///
/// Two separate jobs:
/// - Spacing: the API allows one request per IP every 5 seconds. Before a
///   request goes out we wait until 5 seconds have passed since the last
///   one. All our endpoints are on the same host, so this applies to every
///   request sent by this client.
/// - Retry: when a request still fails for a reason that may go away
///   (a timeout, a 5xx, HTTP 429 or response_code 5), we wait and try again,
///   at most [maxRetries] times, waiting 5 s, then 10 s, then 20 s.
class RetryInterceptor extends Interceptor {
  RetryInterceptor(
    this._dio, {
    Future<void> Function(Duration)? wait,
    DateTime Function()? now,
  }) : _wait = wait ?? Future<void>.delayed,
       _now = now ?? DateTime.now;

  final Dio _dio;
  final Future<void> Function(Duration) _wait;
  final DateTime Function() _now;

  static const minGap = Duration(seconds: 5);
  static const maxRetries = 3;
  static const _retryCountKey = 'retryCount';

  DateTime? _lastRequest;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final now = _now();
    final earliest = _lastRequest?.add(minGap) ?? now;
    final start = earliest.isAfter(now) ? earliest : now;
    // Reserve the slot before waiting, so two requests sent at the same
    // time are still 5 seconds apart.
    _lastRequest = start;
    if (start.isAfter(now)) {
      await _wait(start.difference(now));
    }
    handler.next(options);
  }

  @override
  Future<void> onResponse(
    Response response,
    ResponseInterceptorHandler handler,
  ) async {
    // Open Trivia can answer "too many requests" (code 5) with HTTP 200.
    if (_isRateLimitCode(response.data) &&
        _retryCount(response.requestOptions) < maxRetries) {
      try {
        handler.resolve(await _retry(response.requestOptions));
      } on DioException catch (e) {
        handler.reject(e, true);
      }
      return;
    }
    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (!_shouldRetry(err) || _retryCount(err.requestOptions) >= maxRetries) {
      handler.next(err);
      return;
    }
    try {
      handler.resolve(await _retry(err.requestOptions));
    } on DioException catch (e) {
      // The replay went through the whole chain and failed for good.
      handler.next(e);
    }
  }

  /// Waits 5 s, 10 s or 20 s and sends the same request again.
  Future<Response> _retry(RequestOptions options) async {
    final count = _retryCount(options);
    options.extra[_retryCountKey] = count + 1;
    await _wait(minGap * (1 << count));
    return _dio.fetch(options);
  }

  int _retryCount(RequestOptions options) =>
      options.extra[_retryCountKey] as int? ?? 0;

  bool _isRateLimitCode(dynamic data) =>
      data is Map && data['response_code'] == 5;

  bool _shouldRetry(DioException err) {
    switch (err.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return true;
      case DioExceptionType.badResponse:
        final status = err.response?.statusCode ?? 0;
        return status >= 500 ||
            status == 429 ||
            _isRateLimitCode(err.response?.data);
      default:
        return false;
    }
  }
}
