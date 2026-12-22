import 'package:flutter/foundation.dart';

import '../models/question.dart';
import 'api/api_exceptions.dart';
import 'question_cache.dart';
import 'question_source.dart';

class OfflineQuestionsException implements Exception {
  final String message;

  OfflineQuestionsException(this.message);

  @override
  String toString() => message;
}

class CachedQuestionSource implements QuestionSource {
  final QuestionSource _inner;
  final QuestionCache _cache;

  CachedQuestionSource({required this._inner, required this._cache});

  static bool canPlayOffline(Object error) {
    return error is NoInternetException ||
        error is RequestTimeoutException ||
        error is ServerException;
  }

  @override
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  }) async {
    List<Question> questions;
    try {
      questions = await _inner.getQuestions(
        amount: amount,
        category: category,
        difficulty: difficulty,
      );
    } catch (error, stackTrace) {
      if (!canPlayOffline(error)) {
        rethrow;
      }
      return _getFromCache(amount, category, difficulty, error, stackTrace);
    }

    try {
      await _cache.saveQuestions(questions);
    } catch (e) {
      debugPrint('Could not save questions for offline play: $e');
    }
    return questions;
  }

  Future<List<Question>> _getFromCache(
    int amount,
    String? category,
    String? difficulty,
    Object onlineError,
    StackTrace stackTrace,
  ) async {
    List<Question> questions = await _cache.takeUnused(
      amount: amount,
      category: category,
      difficulty: difficulty,
    );
    if (questions.isNotEmpty) {
      return questions;
    }
    if (onlineError is NoInternetException) {
      throw OfflineQuestionsException(
        'No saved questions for offline play. Play online once to download some.',
      );
    }
    Error.throwWithStackTrace(onlineError, stackTrace);
  }
}
