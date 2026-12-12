/// Which build we are running. Pick it when running the app:
///   flutter run --dart-define=ENV=prod
/// Without the flag the app runs as dev.
enum Environment { dev, prod }

/// Settings for talking to the Open Trivia DB API.
/// Services read these values instead of hard-coding URLs and timeouts.
class AppConfig {
  AppConfig._();

  static const String _envName = String.fromEnvironment(
    'ENV',
    defaultValue: 'dev',
  );

  static final Environment environment = _envName == 'prod'
      ? Environment.prod
      : Environment.dev;

  /// True in dev builds. Request logging is only turned on here.
  static bool get isDev => environment == Environment.dev;

  static const String baseUrl = 'https://opentdb.com';

  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 15);

  static const Map<String, String> defaultHeaders = {
    'Accept': 'application/json',
  };
}
