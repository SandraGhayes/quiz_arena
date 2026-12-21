class PackQuestion {
  final String text;
  final String correctAnswer;
  final List<String> incorrectAnswers;

  const PackQuestion({
    required this.text,
    required this.correctAnswer,
    required this.incorrectAnswers,
  });

  List<String> get options => [correctAnswer, ...incorrectAnswers];

  PackQuestion trimmed() {
    return PackQuestion(
      text: text.trim(),
      correctAnswer: correctAnswer.trim(),
      incorrectAnswers: incorrectAnswers
          .map((answer) => answer.trim())
          .toList(),
    );
  }
}

class QuestionPack {
  final String id;
  final String title;
  final String? description;
  final String? authorUid;
  final String? authorNickname;
  final bool isShared;
  final bool isDownloaded;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<PackQuestion> questions;

  const QuestionPack({
    required this.id,
    required this.title,
    this.description,
    this.authorUid,
    this.authorNickname,
    this.isShared = false,
    this.isDownloaded = false,
    required this.createdAt,
    required this.updatedAt,
    required this.questions,
  });

  bool get canEdit => !isDownloaded;

  /// The id of the shared pack this is. A second copy on the same phone has
  /// "@owner" added to its own id.
  String get sharedId => id.split('@').first;

  QuestionPack withId(String newId) {
    return QuestionPack(
      id: newId,
      title: title,
      description: description,
      authorUid: authorUid,
      authorNickname: authorNickname,
      isShared: isShared,
      isDownloaded: isDownloaded,
      createdAt: createdAt,
      updatedAt: updatedAt,
      questions: questions,
    );
  }

  QuestionPack sharedBy({required String uid, required String nickname}) {
    return QuestionPack(
      id: id,
      title: title,
      description: description,
      authorUid: uid,
      authorNickname: nickname,
      isShared: true,
      isDownloaded: false,
      createdAt: createdAt,
      updatedAt: updatedAt,
      questions: questions,
    );
  }

  int get questionCount => questions.length;

  QuestionPack copyWith({
    String? title,
    String? description,
    bool? isShared,
    DateTime? updatedAt,
    List<PackQuestion>? questions,
  }) {
    return QuestionPack(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      authorUid: authorUid,
      authorNickname: authorNickname,
      isShared: isShared ?? this.isShared,
      isDownloaded: isDownloaded,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      questions: questions ?? this.questions,
    );
  }
}
