import '../models/question.dart';

abstract class QuestionSource {
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  });
}
