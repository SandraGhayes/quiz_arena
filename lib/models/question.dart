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

  /// Reads one item of the "results" list from Open Trivia's api.php.
  /// We ask the API for encode=url3986 because the default format sends
  /// HTML entities such as &quot; and &#039; that would show up as-is on
  /// screen. url3986 text is decoded exactly with Uri.decodeComponent.
  factory Question.fromApiJson(Map<String, dynamic> json) {
    return Question(
      text: _decode(json['question']),
      category: _decode(json['category']),
      difficulty: _decode(json['difficulty']),
      correctAnswer: _decode(json['correct_answer']),
      incorrectAnswers: (json['incorrect_answers'] as List)
          .map(_decode)
          .toList(),
    );
  }

  static String _decode(dynamic value) => Uri.decodeComponent(value as String);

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
