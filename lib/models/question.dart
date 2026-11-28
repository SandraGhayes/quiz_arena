class Question {
  final String text;
  final String category;
  final String difficulty;
  final String correctAnswer;
  final List<String> incorrectAnswers;
  final List<String> answers;

  Question({
    required this.text,
    required this.category,
    required this.difficulty,
    required this.correctAnswer,
    required this.incorrectAnswers,
  }) : answers = [correctAnswer, ...incorrectAnswers]..shuffle();

  bool isCorrect(String? answer) {
    return answer == correctAnswer;
  }
}
