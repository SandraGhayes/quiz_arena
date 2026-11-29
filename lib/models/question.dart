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

  factory Question.fromMap(Map<String, dynamic> map) {
    return Question(
      text: map['text'] as String,
      category: map['category'] as String,
      difficulty: map['difficulty'] as String,
      correctAnswer: map['correctAnswer'] as String,
      incorrectAnswers: List<String>.from(map['incorrectAnswers'] as List),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'text': text,
      'category': category,
      'difficulty': difficulty,
      'correctAnswer': correctAnswer,
      'incorrectAnswers': incorrectAnswers,
    };
  }

  bool isCorrect(String? answer) {
    return answer == correctAnswer;
  }
}
