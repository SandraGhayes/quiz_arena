import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/services/pack_question_source.dart';

import '../helpers/pack_test_data.dart';

void main() {
  test('gives every pack question with the pack title as category', () async {
    PackQuestionSource source = PackQuestionSource(
      makePack(
        questions: [
          makePackQuestion('Q1'),
          makePackQuestion('Q2'),
          makePackQuestion('Q3'),
        ],
      ),
    );

    List<Question> questions = await source.getQuestions(amount: 3);

    expect(questions.map((q) => q.text).toSet(), {'Q1', 'Q2', 'Q3'});
    expect(questions.first.category, 'Flutter Basics');
    expect(questions.first.difficulty, PackQuestionSource.difficultyLabel);
    expect(questions.first.correctAnswer, 'Dart');
    expect(questions.first.answers, hasLength(4));
  });

  test('shuffles the questions', () async {
    PackQuestionSource source = PackQuestionSource(
      makePack(
        questions: [for (int i = 1; i <= 10; i++) makePackQuestion('Q$i')],
      ),
      random: Random(7),
    );

    List<String> first = (await source.getQuestions(amount: 10))
        .map((q) => q.text)
        .toList();
    List<String> second = (await source.getQuestions(amount: 10))
        .map((q) => q.text)
        .toList();

    expect(first.toSet(), second.toSet());
    expect(first, isNot(second));
  });

  test('never gives more questions than asked for', () async {
    PackQuestionSource source = PackQuestionSource(
      makePack(questions: [makePackQuestion('Q1'), makePackQuestion('Q2')]),
    );

    expect(await source.getQuestions(amount: 1), hasLength(1));
    expect(await source.getQuestions(amount: 10), hasLength(2));
  });
}
