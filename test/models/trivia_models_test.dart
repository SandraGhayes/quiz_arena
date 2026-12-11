import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/models/trivia_category.dart';

void main() {
  group('TriviaCategory', () {
    test('fromJson reads id and name', () {
      final category = TriviaCategory.fromJson({
        'id': 9,
        'name': 'General Knowledge',
      });
      expect(category.id, 9);
      expect(category.name, 'General Knowledge');
    });

    test('toMap and fromMap round trip', () {
      const category = TriviaCategory(id: 21, name: 'Sports');
      final copy = TriviaCategory.fromMap(category.toMap());
      expect(copy.id, 21);
      expect(copy.name, 'Sports');
    });
  });

  group('Question.fromApiJson', () {
    // An api.php result as sent with encode=url3986.
    final json = {
      'type': 'multiple',
      'difficulty': 'easy',
      'category': 'Entertainment%3A%20Film',
      'question':
          'Which%20%22Caf%C3%A9%22%20is%20in%20Tom%20%26%20Jerry%27s%20film%3F',
      'correct_answer': 'Caf%C3%A9%20Paris',
      'incorrect_answers': ['Joe%27s', 'Rock%20%26%20Roll', 'M%C3%BCnchen'],
    };

    test('decodes quotes, apostrophes, & and non-ASCII text', () {
      final question = Question.fromApiJson(json);
      expect(question.text, 'Which "Café" is in Tom & Jerry\'s film?');
      expect(question.category, 'Entertainment: Film');
      expect(question.difficulty, 'easy');
      expect(question.correctAnswer, 'Café Paris');
      expect(question.incorrectAnswers, ["Joe's", 'Rock & Roll', 'München']);
    });

    test('answers hold the correct answer and the 3 incorrect ones', () {
      final question = Question.fromApiJson(json);
      expect(question.answers, hasLength(4));
      expect(
        question.answers,
        containsAll(["Café Paris", "Joe's", 'Rock & Roll', 'München']),
      );
    });

    test('isCorrect only accepts the correct answer', () {
      final question = Question.fromApiJson(json);
      expect(question.isCorrect('Café Paris'), isTrue);
      expect(question.isCorrect("Joe's"), isFalse);
      expect(question.isCorrect(null), isFalse);
    });
  });
}
