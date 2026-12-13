import 'dart:math';

import '../models/question.dart';
import '../models/question_pack.dart';
import 'question_source.dart';

class PackQuestionSource implements QuestionSource {
  static const String difficultyLabel = 'custom';

  PackQuestionSource(this._pack, {Random? random})
    : _random = random ?? Random();

  final QuestionPack _pack;
  final Random _random;

  @override
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  }) async {
    List<Question> questions = [
      for (PackQuestion question in _pack.questions)
        Question(
          text: question.text,
          category: _pack.title,
          difficulty: difficultyLabel,
          correctAnswer: question.correctAnswer,
          incorrectAnswers: question.incorrectAnswers,
        ),
    ]..shuffle(_random);
    return questions.take(amount).toList();
  }
}
