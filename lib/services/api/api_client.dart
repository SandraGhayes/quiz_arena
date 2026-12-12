import 'package:dio/dio.dart';

import '../../config/app_config.dart';
import 'error_mapping_interceptor.dart';
import 'logging_interceptor.dart';
import 'retry_interceptor.dart';
import 'token_interceptor.dart';

/// Builds the one Dio client the app uses for Open Trivia DB.
///
/// Interceptor order matters. In Dio 5, requests, responses and errors all
/// pass through the interceptors in the order they were added:
///   1. LoggingInterceptor (dev only): sees everything first.
///   2. TokenInterceptor: adds the session token; fixes response codes 3/4
///      by getting a new token before anything treats them as errors.
///   3. RetryInterceptor: spaces requests 5 s apart and retries timeouts,
///      5xx, 429 and response_code 5.
///   4. ErrorMappingInterceptor: last, so it only sees the final outcome
///      and turns it into an ApiException.
class ApiClient {
  ApiClient._();

  /// [adapter], [wait] and [now] are only for tests: a fake network and
  /// a fake clock, so tests don't go online or really wait.
  static Dio create({
    HttpClientAdapter? adapter,
    Future<void> Function(Duration)? wait,
    DateTime Function()? now,
  }) {
    final options = BaseOptions(
      baseUrl: AppConfig.baseUrl,
      connectTimeout: AppConfig.connectTimeout,
      receiveTimeout: AppConfig.receiveTimeout,
      headers: AppConfig.defaultHeaders,
      responseType: ResponseType.json,
    );

    final dio = Dio(options);
    // Plain client for api_token.php only, so token requests don't go
    // through the interceptors below.
    final tokenDio = Dio(options);
    if (adapter != null) {
      dio.httpClientAdapter = adapter;
      tokenDio.httpClientAdapter = adapter;
    }

    if (AppConfig.isDev) {
      dio.interceptors.add(LoggingInterceptor());
    }
    dio.interceptors.addAll([
      TokenInterceptor(dio, tokenDio: tokenDio),
      RetryInterceptor(dio, wait: wait, now: now),
      ErrorMappingInterceptor(),
    ]);
    return dio;
  }
}
