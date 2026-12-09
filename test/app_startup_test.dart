import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/main.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/screens/firebase_error_screen.dart';
import 'package:quiz_arena/screens/home_screen.dart';
import 'package:quiz_arena/screens/pass_and_play/pass_and_play_setup_screen.dart';
import 'package:quiz_arena/screens/user_account/login_screen.dart';

void main() {
  testWidgets('keeps the splash visible for two seconds on fast startup', (
    tester,
  ) async {
    final initialization = Completer<void>();
    await tester.pumpWidget(
      QuizArenaApp(initializeFirebase: () => initialization.future),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);

    initialization.complete();
    await tester.pump(const Duration(milliseconds: 1999));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);

    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('keeps the splash visible while Firebase is still initializing', (
    tester,
  ) async {
    final initialization = Completer<void>();
    await tester.pumpWidget(
      QuizArenaApp(initializeFirebase: () => initialization.future),
    );

    await tester.pump(const Duration(seconds: 3));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);

    initialization.complete();
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('shows the startup error and retries Firebase initialization', (
    tester,
  ) async {
    final firstAttempt = Completer<void>();
    final retry = Completer<void>();
    var attempts = 0;
    await tester.pumpWidget(
      QuizArenaApp(
        initializeFirebase: () {
          attempts++;
          return attempts == 1 ? firstAttempt.future : retry.future;
        },
      ),
    );

    firstAttempt.completeError(StateError('Test initialization failure'));
    await tester.pump(const Duration(seconds: 2));

    expect(find.byType(FirebaseErrorScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.textContaining('Test initialization failure'), findsNothing);

    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(attempts, 2);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    retry.complete();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(FirebaseErrorScreen), findsNothing);
  });

  testWidgets('opens Pass & Play when Firebase cannot initialize', (
    tester,
  ) async {
    await tester.pumpWidget(
      QuizArenaApp(
        initializeFirebase: () {
          throw UnsupportedError('Firebase is unavailable in this test');
        },
      ),
    );
    await tester.pump(const Duration(seconds: 2));

    await tester.tap(find.text('Play offline'));
    await tester.pumpAndSettle();

    expect(find.byType(PassAndPlaySetupScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byType(FirebaseErrorScreen), findsOneWidget);
  });
  testWidgets('opens both account screens and returns to login', (
    tester,
  ) async {
    await tester.pumpWidget(QuizArenaApp(initializeFirebase: () async {}));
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
      expect(find.widgetWithText(AppBar, title), findsOneWidget);
      expect(find.widgetWithText(FilledButton, action), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);

      if (title == 'Forgot Password') {
        final email = find.byType(EditableText);
        expect(
          tester.widget<EditableText>(email).keyboardType,
          TextInputType.emailAddress,
        );
        expect(tester.widget<EditableText>(email).autocorrect, isFalse);
        await tester.enterText(email, 'player@example.com');
        expect(find.text('player@example.com'), findsOneWidget);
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

  testWidgets('toggles each password field independently', (tester) async {
    await tester.pumpWidget(QuizArenaApp(initializeFirebase: () async {}));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    final fields = find.byType(EditableText);
    expect(tester.widget<EditableText>(fields.at(1)).obscureText, isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(fields.at(1)).obscureText, isFalse);

    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();
    expect(find.text('3–15 characters'), findsOneWidget);
    expect(tester.widget<EditableText>(fields.at(2)).obscureText, isTrue);
    expect(tester.widget<EditableText>(fields.at(3)).obscureText, isTrue);

    await tester.tap(find.byTooltip('Show confirm password'));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(fields.at(2)).obscureText, isTrue);
    expect(tester.widget<EditableText>(fields.at(3)).obscureText, isFalse);

    await tester.tap(find.byTooltip('Show password'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hide confirm password'));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(fields.at(2)).obscureText, isFalse);
    expect(tester.widget<EditableText>(fields.at(3)).obscureText, isTrue);
  });

  testWidgets('opens and closes the profile screens from Home', (tester) async {
    final auth = _TestAuthViewModel();
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthViewModel>(
        create: (context) => auth,
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    final login = find.widgetWithText(FilledButton, 'Login');
    await tester.tap(login);
    await tester.pumpAndSettle();
    expect(find.text('Please enter an email address.'), findsOneWidget);
    expect(find.text('Please enter a password.'), findsOneWidget);
    expect(auth.isLoading, isFalse);

    final loginFields = find.byType(TextFormField);
    await tester.enterText(loginFields.first, 'player@example.com');
    await tester.enterText(loginFields.last, 'short');
    await tester.tap(login);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(find.byType(HomeScreen), findsNothing);

    auth.loginResult.complete(false);
    await tester.pumpAndSettle();
    expect(find.text('Incorrect email or password.'), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);

    auth.loginResult = Completer<bool>();
    await tester.tap(login);
    auth.loginResult.complete(true);
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Profile'), findsOneWidget);
    expect(find.text('QuizMaster'), findsOneWidget);
    expect(find.text('player@example.com'), findsOneWidget);
    expect(find.text('Registered'), findsOneWidget);
    expect(find.text('Logout'), findsOneWidget);

    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Edit Profile'), findsOneWidget);
    expect(find.text('3–15 characters'), findsOneWidget);
    expect(find.text('Save Changes'), findsOneWidget);

    final fields = find.byType(EditableText);
    expect(
      tester.widget<EditableText>(fields.first).controller.text,
      'QuizMaster',
    );
    final email = tester.widget<EditableText>(fields.last);
    expect(email.controller.text, 'player@example.com');
    expect(email.readOnly, isTrue);
    await tester.enterText(fields.first, 'NewName');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('QuizMaster'), findsOneWidget);

    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Profile'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}

class _TestAuthViewModel extends AuthViewModel {
  Completer<bool> loginResult = Completer<bool>();

  @override
  Future<bool> login({required String email, required String password}) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    final success = await loginResult.future;
    if (!success) errorMessage = 'Incorrect email or password.';
    isLoading = false;
    notifyListeners();
    return success;
  }
}
