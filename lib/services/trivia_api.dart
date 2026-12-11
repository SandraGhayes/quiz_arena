import 'package:dio/dio.dart';

import '../models/question.dart';
import '../models/trivia_category.dart';
import 'api/api_exceptions.dart';

/// API service for Open Trivia DB: builds the requests and turns the JSON
/// into models. Screens never use this directly; they go through a provider.
///
/// The Dio client is passed in, so the base URL, timeouts and interceptors
/// are set up in one place and tests can pass a fake one.
class TriviaApi {
  final Dio _dio;

  TriviaApi(this._dio);

  /// GET /api_category.php
  Future<List<TriviaCategory>> getCategories() async {
    final response = await _get('/api_category.php');
    final List<dynamic> data = response.data['trivia_categories'];
    return data
        .map((json) => TriviaCategory.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// GET /api.php
  /// category and difficulty are only sent when given, so the API mixes
  /// all categories or difficulties otherwise.
  Future<List<Question>> getQuestions({
    required int amount,
    int? categoryId,
    String? difficulty,
  }) async {
    final response = await _get(
      '/api.php',
      queryParameters: {
        'amount': amount,
        'type': 'multiple',
        'encode': 'url3986', // see Question.fromApiJson
        if (categoryId != null) 'category': categoryId,
        if (difficulty != null) 'difficulty': difficulty,
      },
    );
    final List<dynamic> data = response.data['results'];
    return data
        .map((json) => Question.fromApiJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Callers get the ApiException set by ErrorMappingInterceptor
  /// instead of Dio's own DioException.
  Future<Response> _get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      return await _dio.get(path, queryParameters: queryParameters);
    } on DioException catch (e) {
      if (e.error is ApiException) throw e.error as ApiException;
      rethrow;
    }
  }
}
