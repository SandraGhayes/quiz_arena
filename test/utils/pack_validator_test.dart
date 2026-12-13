import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/question_pack.dart';
import 'package:quiz_arena/utils/pack_validator.dart';

import '../helpers/pack_test_data.dart';

void main() {
  group('title and description', () {
    test('the title is required', () {
      expect(PackValidator.validateTitle(null), isNotNull);
      expect(PackValidator.validateTitle('   '), isNotNull);
    });

    test('the title has a maximum length', () {
      expect(PackValidator.validateTitle('a' * 51), isNotNull);
      expect(PackValidator.validateTitle('a' * 50), isNull);
    });

    test('the description is optional but limited', () {
      expect(PackValidator.validateDescription(null), isNull);
      expect(PackValidator.validateDescription(''), isNull);
      expect(PackValidator.validateDescription('a' * 201), isNotNull);
    });
  });

  group('one question', () {
    test('a correct question has no error', () {
      expect(
        PackValidator.validateQuestion(makePackQuestion('What is Flutter?')),
        isNull,
      );
    });

    test('the question text is required', () {
      expect(PackValidator.validateQuestion(makePackQuestion('  ')), isNotNull);
    });

    test('every option must be filled in', () {
      PackQuestion question = makePackQuestion(
        'What is Flutter?',
        wrong: ['Kotlin', ' ', 'Java'],
      );

      expect(PackValidator.validateQuestion(question), isNotNull);
    });

    test('the correct answer must be filled in', () {
      PackQuestion question = makePackQuestion('What is Flutter?', correct: '');

      expect(PackValidator.validateQuestion(question), isNotNull);
    });

    test('options must be different, ignoring case and spaces', () {
      PackQuestion question = makePackQuestion(
        'What is Flutter?',
        correct: 'Dart',
        wrong: ['Kotlin', ' dart ', 'Java'],
      );

      expect(
        PackValidator.validateQuestion(question),
        'The four options must all be different.',
      );
    });

    test('needs exactly one correct answer and three wrong ones', () {
      expect(
        PackValidator.validateQuestion(
          makePackQuestion('Q', wrong: ['Kotlin', 'Swift']),
        ),
        isNotNull,
      );
      expect(
        PackValidator.validateQuestion(
          makePackQuestion('Q', wrong: ['Kotlin', 'Swift', 'Java', 'Go']),
        ),
        isNotNull,
      );
    });
  });

  group('whole pack', () {
    test('a correct pack has no errors', () {
      expect(PackValidator.validatePack(makePack()), isEmpty);
    });

    test('a pack needs at least one question', () {
      expect(PackValidator.validatePack(makePack(questions: [])), isNotEmpty);
    });

    test('a pack can have at most 50 questions', () {
      List<PackQuestion> questions = [
        for (int i = 1; i <= 51; i++) makePackQuestion('Question $i'),
      ];

      expect(
        PackValidator.validatePack(makePack(questions: questions)),
        contains('A pack can have at most 50 questions.'),
      );
    });

    test('errors say which question is wrong', () {
      QuestionPack pack = makePack(
        questions: [
          makePackQuestion('First question'),
          makePackQuestion(''),
        ],
      );

      expect(
        PackValidator.validatePack(pack),
        ['Question 2: Please enter the question.'],
      );
    });

    test('the same question cannot appear twice', () {
      QuestionPack pack = makePack(
        questions: [
          makePackQuestion('What is Dart?'),
          makePackQuestion('Something else'),
          makePackQuestion('what is  dart?'),
        ],
      );

      expect(
        PackValidator.validatePack(pack),
        ['Question 3 is the same as question 1.'],
      );
    });

    test('collects title and question errors together', () {
      QuestionPack pack = makePack(title: '', questions: [makePackQuestion('')]);

      expect(PackValidator.validatePack(pack), hasLength(2));
    });
  });
}
