import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/user_service.dart';

void main() {
  test('invalid nicknames are rejected before accessing Firestore', () async {
    await expectLater(
      UserService().createUser('player', 'bad-name'),
      throwsA(
        isA<ProfileException>().having(
          (error) => error.message,
          'message',
          'Use only letters, numbers and _.',
        ),
      ),
    );
  });
}
