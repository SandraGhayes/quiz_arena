import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/utils/validators.dart';

void main() {
  group('validateNickname', () {
    test('accepts nicknames at both length limits', () {
      expect(validateNickname(' A_1 '), isNull);
      expect(validateNickname('Player123456789'), isNull);
    });

    test('rejects nicknames outside the length limits', () {
      const message = 'Nickname must be between 3 and 15 characters.';
      expect(validateNickname('A1'), message);
      expect(validateNickname('Player1234567890'), message);
    });
  });

  group('validateEmail', () {
    test('accepts an email with surrounding spaces', () {
      expect(validateEmail(' player@example.com '), isNull);
    });

    test('rejects spaces inside an email address', () {
      expect(
        validateEmail('player name@example.com'),
        'Please enter a valid email address.',
      );
    });
  });

  group('validatePassword', () {
    test('checks the six-character signup boundary', () {
      expect(
        validatePassword('abcde'),
        'Password must be at least 6 characters.',
      );
      expect(validatePassword('abcdef'), isNull);
    });

    test('login still requires a password without checking its length', () {
      expect(
        validatePassword('', checkLength: false),
        'Please enter a password.',
      );
      expect(validatePassword('abcde', checkLength: false), isNull);
    });
  });

  group('validateConfirmPassword', () {
    test('requires a confirmation', () {
      expect(
        validateConfirmPassword('', 'secret'),
        'Please confirm your password.',
      );
    });

    test('requires the exact password', () {
      expect(
        validateConfirmPassword('Secret', 'secret'),
        'Passwords do not match.',
      );
      expect(validateConfirmPassword('secret', 'secret'), isNull);
    });
  });
}
