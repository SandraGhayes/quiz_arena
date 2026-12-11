import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Prints every request, response and error to the debug console:
///   --> GET https://opentdb.com/api.php?amount=10
///   <-- 200 https://opentdb.com/api.php?amount=10 (123 ms)
///
/// ApiClient only adds this in dev builds (AppConfig.isDev), so release
/// builds don't log URLs or tokens.
class LoggingInterceptor extends Interceptor {
  static const _stopwatchKey = 'logStopwatch';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_stopwatchKey] = Stopwatch()..start();
    debugPrint('--> ${options.method} ${options.uri}');
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final options = response.requestOptions;
    debugPrint(
      '<-- ${response.statusCode} ${options.uri} (${_elapsed(options)} ms)',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    debugPrint('<-- ERROR ${err.type.name} ${err.requestOptions.uri}');
    handler.next(err);
  }

  int? _elapsed(RequestOptions options) {
    final stopwatch = options.extra[_stopwatchKey];
    return stopwatch is Stopwatch ? stopwatch.elapsedMilliseconds : null;
  }
}
