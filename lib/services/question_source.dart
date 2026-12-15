import '../models/question.dart';

/// Where games get their questions from. main.dart picks one
/// implementation (API with the offline cache), and pass-and-play, solo and
/// challenges all use it, so no screen knows where questions come from.
abstract class QuestionSource {
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  });
}
