import 'package:dio/dio.dart';

import '../../config/app_config.dart';

/// Adds an Open Trivia session token to every question request.
///
/// With a token the API never sends the same question twice in one
/// session, which the project spec asks for. When the token expires
/// (response_code 3) or runs out of questions (response_code 4), we get a
/// new one and replay the request once.
class TokenInterceptor extends Interceptor {
  /// [mainDio] is the client this interceptor is added to; it is used to
  /// replay a request. [tokenDio] is a separate plain client used only for
  /// api_token.php, so token requests don't run through these interceptors.
  TokenInterceptor(this._mainDio, {Dio? tokenDio})
    : _tokenDio =
          tokenDio ??
          Dio(
            BaseOptions(
              baseUrl: AppConfig.baseUrl,
              connectTimeout: AppConfig.connectTimeout,
              receiveTimeout: AppConfig.receiveTimeout,
            ),
          );

  final Dio _mainDio;
  final Dio _tokenDio;
  String? _token;

  static const _retriedKey = 'tokenRetried';

  bool _isQuestionRequest(RequestOptions options) =>
      options.path.endsWith('api.php');

  Future<String?> _requestToken() async {
    try {
      final response = await _tokenDio.get(
        '/api_token.php',
        queryParameters: {'command': 'request'},
      );
      return response.data['token'] as String?;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (_isQuestionRequest(options)) {
      _token ??= await _requestToken();
      // If getting a token failed we still ask for questions without one,
      // so the game is not blocked.
      if (_token != null) {
        options.queryParameters['token'] = _token;
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onResponse(
    Response response,
    ResponseInterceptorHandler handler,
  ) async {
    final options = response.requestOptions;
    final data = response.data;
    final code = data is Map ? data['response_code'] : null;
    final tokenProblem = code == 3 || code == 4;

    // Only replay once, so a second 3/4 can't cause an endless loop.
    if (!_isQuestionRequest(options) ||
        !tokenProblem ||
        options.extra[_retriedKey] == true) {
      handler.next(response);
      return;
    }

    _token = await _requestToken();
    if (_token == null) {
      handler.next(response);
      return;
    }

    options.extra[_retriedKey] = true;
    options.queryParameters['token'] = _token;
    try {
      handler.resolve(await _mainDio.fetch(options));
    } on DioException catch (e) {
      handler.reject(e, true);
    }
  }
}
