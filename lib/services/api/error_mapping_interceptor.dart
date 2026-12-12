import 'dart:io';

import 'package:dio/dio.dart';

import 'api_exceptions.dart';

/// Turns network failures and Open Trivia error codes into ApiExceptions,
/// so the rest of the app only deals with one kind of error.
///
/// Order matters: in Dio, response interceptors run in the order they are
/// added. Add TokenInterceptor BEFORE this one, so token codes 3 and 4 are
/// fixed by getting a new token before they would become errors here.
class ErrorMappingInterceptor extends Interceptor {
  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final data = response.data;
    final code = data is Map ? data['response_code'] : null;
    if (code is int && code != 0) {
      // true: let onError below still run for this error.
      handler.reject(
        DioException(
          requestOptions: response.requestOptions,
          response: response,
          error: ApiException.fromResponseCode(code),
          type: DioExceptionType.badResponse,
        ),
        true,
      );
      return;
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    // Already mapped (for example a response_code error from onResponse).
    if (err.error is ApiException) {
      handler.next(err);
      return;
    }
    handler.reject(
      DioException(
        requestOptions: err.requestOptions,
        response: err.response,
        type: err.type,
        error: _map(err),
      ),
    );
  }

  ApiException _map(DioException err) {
    switch (err.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const RequestTimeoutException();
      case DioExceptionType.connectionError:
        return const NoInternetException();
      case DioExceptionType.badResponse:
        if (err.response?.statusCode == 429) {
          return const RateLimitException();
        }
        return const ServerException();
      default:
        if (err.error is SocketException) {
          return const NoInternetException();
        }
        return const ServerException();
    }
  }
}
