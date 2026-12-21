import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/main.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/screens/home_screen.dart';
import 'package:quiz_arena/screens/user_account/login_screen.dart';
import 'package:quiz_arena/screens/user_account/sign_up.dart';
import 'package:quiz_arena/services/pending_score_store.dart';

import '../../helpers/account_test_fakes.dart';

void main() {
  testWidgets('signs in as a guest with an empty form and logs out', (
    tester,
  ) async {
    final sessions = StreamController<User?>();
    addTearDown(sessions.close);
    final repository = TestSessionRepository(sessions);
    late AuthViewModel auth;
    await tester.pumpWidget(
      Provider<PendingScoreStore>.value(
        value: _TestPendingScores(),
        child: QuizArenaApp(
          initializeFirebase: () async {},
          createAuthViewModel: () => auth = AuthViewModel(
            authStateChanges: sessions.stream,
            authRepository: repository,
            userService: TestAccountUserService(null),
          ),
        ),
      ),
    );
    sessions.add(null);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    final guestButton = find.widgetWithText(
      OutlinedButton,
      'Continue as Guest',
    );
    await tester.tap(guestButton);
    await tester.pump();
    expect(auth.isLoading, isTrue);
    expect(await auth.loginAsGuest(), isFalse);
    expect(repository.guestLoginCalls, 1);
    expect(tester.widget<OutlinedButton>(guestButton).onPressed, isNull);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    for (final label in ['Create Account', 'Forgot Password?']) {
      final button = find.widgetWithText(TextButton, label);
      expect(tester.widget<TextButton>(button).onPressed, isNull);
    }
    expect(find.text('Please enter an email address.'), findsNothing);
    expect(find.text('Please enter a password.'), findsNothing);

    repository.guestResult.completeError(
      FirebaseAuthException(code: 'operation-not-allowed'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Guest mode is currently unavailable.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    repository.guestResult = Completer<UserCredential>();
    await tester.tap(guestButton);
    expect(auth.errorMessage, isNull);
    repository.guestResult.complete(TestAccountCredential());
    sessions.add(TestAccountUser(isAnonymous: true));
    await tester.pumpAndSettle();

    final home = find.byType(HomeScreen);
    expect(home, findsOneWidget);
    expect(auth.isGuest, isTrue);
    expect(Navigator.of(tester.element(home)).canPop(), isFalse);

    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(Chip, 'Guest'), findsOneWidget);
    expect(find.text('Email'), findsNothing);
    expect(find.text('Member since'), findsNothing);
    expect(find.text('Total earned points'), findsOneWidget);
    expect(find.text('420'), findsOneWidget);
    expect(find.text('Edit Profile'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Create Account'), findsOneWidget);

    repository.logoutResult.complete();
    final logout = find.widgetWithText(OutlinedButton, 'Logout');
    await tester.tap(logout);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('lose access to your guest progress'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(auth.isGuest, isTrue);
    expect(repository.logoutCalls, 0);

    await tester.tap(logout);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Logout'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(auth.isGuest, isFalse);
  });

  testWidgets('opens both account screens and returns to login', (
    tester,
  ) async {
    await tester.pumpWidget(
      QuizArenaApp(
        initializeFirebase: () async {},
        createAuthViewModel: signedOutAuth,
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    final login = find.byType(LoginScreen);
    expect(Navigator.of(tester.element(login)).canPop(), isFalse);
    expect(find.text('Continue as Guest'), findsOneWidget);

    for (final (button, title, action) in [
      ('Create Account', 'Create Account', 'Create Account'),
      ('Forgot Password?', 'Forgot Password', 'Send Reset Link'),
    ]) {
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, action), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);

      if (title == 'Forgot Password') {
        expect(find.widgetWithText(AppBar, title), findsOneWidget);
        final email = find.byType(EditableText);
        expect(
          tester.widget<EditableText>(email).keyboardType,
          TextInputType.emailAddress,
        );
        expect(tester.widget<EditableText>(email).autocorrect, isFalse);
        await tester.enterText(email, 'player@example.com');
        expect(find.text('player@example.com'), findsOneWidget);
      } else {
        final signUp = tester.widget<SignUpScreen>(find.byType(SignUpScreen));
        expect(signUp.isGuestUpgrade, isFalse);
        expect(find.text('Join Quiz Arena'), findsOneWidget);
        expect(find.text('Upgrade Your Account'), findsNothing);
      }

      await tester.tap(find.text('Back to Login'));
      await tester.pumpAndSettle();
      expect(login, findsOneWidget);

      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(login, findsOneWidget);
    }
  });
}

class _TestPendingScores extends PendingScoreStore {
  _TestPendingScores() : super(() async => throw UnimplementedError());

  @override
  Future<int> pendingPoints(String uid) async => uid == 'test-player' ? 420 : 0;
}
