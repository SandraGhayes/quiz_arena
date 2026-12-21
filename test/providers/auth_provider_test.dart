import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/services/auth_service.dart';

import '../helpers/member3_fakes.dart';

void main() {
  late _AccountRepository repository;
  late _AccountProfiles profiles;
  late AuthViewModel auth;

  setUp(() {
    repository = _AccountRepository();
    profiles = _AccountProfiles();
    auth = AuthViewModel(
      authStateChanges: const Stream<User?>.empty(),
      authRepository: repository,
      userService: profiles,
    );
  });

  tearDown(() => auth.dispose());

  group('registration', () {
    test('rejects a reserved nickname before creating an account', () async {
      profiles.addUser('existing-player', 'QuizMaster');

      final registered = await auth.register(
        nickname: 'quizmaster',
        email: 'player@example.com',
        password: 'secret123',
      );

      expect(registered, isFalse);
      expect(auth.errorMessage, 'This nickname is already taken.');
      expect(repository.registrationCalls, 0);
    });

    test('shows the email conflict without signing the player in', () async {
      repository.registrationError = 'email-already-in-use';

      final registered = await auth.register(
        nickname: 'QuizMaster',
        email: 'player@example.com',
        password: 'secret123',
      );

      expect(registered, isFalse);
      expect(auth.errorMessage, 'This email is already registered.');
      expect(auth.currentUser, isNull);
      expect(auth.isRegistering, isFalse);
    });
  });

  group('login', () {
    for (final error in ['invalid-credential', 'user-not-found']) {
      test('shows the same credentials error for $error', () async {
        repository.loginError = error;

        final loggedIn = await auth.login(
          email: 'player@example.com',
          password: 'secret123',
        );

        expect(loggedIn, isFalse);
        expect(auth.errorMessage, 'Incorrect email or password.');
        expect(auth.isLoading, isFalse);
      });
    }

    test('shows a connection error when Firebase cannot be reached', () async {
      repository.loginError = 'network-request-failed';

      final loggedIn = await auth.login(
        email: 'player@example.com',
        password: 'secret123',
      );

      expect(loggedIn, isFalse);
      expect(auth.errorMessage, 'Please check your internet connection.');
      expect(auth.isLoading, isFalse);
    });
  });
}

class _AccountRepository extends AuthRepository {
  int registrationCalls = 0;
  String registrationError = 'unexpected-registration';
  String loginError = 'invalid-credential';

  @override
  Future<UserCredential> register({
    required String email,
    required String password,
  }) async {
    registrationCalls++;
    throw FirebaseAuthException(code: registrationError);
  }

  @override
  Future<UserCredential> login({
    required String email,
    required String password,
  }) async {
    throw FirebaseAuthException(code: loginError);
  }
}

class _AccountProfiles extends FakeUserService {
  @override
  Future<bool> isNicknameTaken(String nickname, {String? forUid}) async {
    final profile = await findByNickname(nickname);
    return profile != null && profile.uid != forUid;
  }
}
