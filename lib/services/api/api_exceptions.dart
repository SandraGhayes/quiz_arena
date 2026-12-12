/// Errors from the trivia API. Each one carries a message that can be
/// shown to the player as-is.
class ApiException implements Exception {
  final String message;

  const ApiException(this.message);

  /// Maps a non-zero Open Trivia "response_code" to an exception.
  /// Code 0 means success, so only call this when the code is not 0.
  static ApiException fromResponseCode(int code) {
    switch (code) {
      case 1:
        return const NotEnoughQuestionsException();
      case 2:
        return const InvalidRequestException();
      case 3:
      case 4:
        return const TokenException();
      case 5:
        return const RateLimitException();
      default:
        return ServerException(
          'Unexpected response from the server (code $code).',
        );
    }
  }

  @override
  String toString() => message;
}

class NoInternetException extends ApiException {
  const NoInternetException([
    super.message =
        'No internet connection. Check your connection and try again.',
  ]);
}

class RequestTimeoutException extends ApiException {
  const RequestTimeoutException([
    super.message = 'The server took too long to answer. Please try again.',
  ]);
}

class ServerException extends ApiException {
  const ServerException([
    super.message = 'Server error. Please try again later.',
  ]);
}

/// response_code 1
class NotEnoughQuestionsException extends ApiException {
  const NotEnoughQuestionsException([
    super.message =
        'There are not enough questions for this category and difficulty. '
        'Try fewer questions or another difficulty.',
  ]);
}

/// response_code 2
class InvalidRequestException extends ApiException {
  const InvalidRequestException([
    super.message =
        'The quiz settings are not valid. Please change them and try again.',
  ]);
}

/// response_code 3 (token not found) and 4 (token used up)
class TokenException extends ApiException {
  const TokenException([
    super.message = 'The question session expired. Please start a new game.',
  ]);
}

/// response_code 5
class RateLimitException extends ApiException {
  const RateLimitException([
    super.message =
        'Too many requests. Please wait a few seconds and try again.',
  ]);
}
