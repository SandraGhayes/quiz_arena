import 'package:quiz_arena/models/question_pack.dart';

PackQuestion makePackQuestion(
  String text, {
  String correct = 'Dart',
  List<String> wrong = const ['Kotlin', 'Swift', 'Java'],
}) {
  return PackQuestion(text: text, correctAnswer: correct, incorrectAnswers: wrong);
}

QuestionPack makePack({
  String title = 'Flutter Basics',
  String? description,
  List<PackQuestion>? questions,
}) {
  DateTime time = DateTime(2026, 12, 1);
  return QuestionPack(
    id: 'pack-1',
    title: title,
    description: description,
    createdAt: time,
    updatedAt: time,
    questions: questions ?? [makePackQuestion('Which language does Flutter use?')],
  );
}
