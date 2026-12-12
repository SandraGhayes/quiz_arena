import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/utils/validators.dart';

void main() {
  group('validateQuestionCount', () {
    test('empty is required', () {
      expect(
        validateQuestionCount(''),
        'Please enter the number of questions.',
      );
      expect(validateQuestionCount(null), isNotNull);
    });

    test('must be a whole number', () {
      expect(validateQuestionCount('ten'), 'Please enter a whole number.');
      expect(validateQuestionCount('7.5'), 'Please enter a whole number.');
    });

    test('must be between 5 and 50', () {
      expect(validateQuestionCount('4'), 'Choose between 5 and 50 questions.');
      expect(validateQuestionCount('51'), 'Choose between 5 and 50 questions.');
    });

    test('valid counts pass', () {
      expect(validateQuestionCount('5'), isNull);
      expect(validateQuestionCount(' 10 '), isNull);
      expect(validateQuestionCount('50'), isNull);
    });
  });
}
