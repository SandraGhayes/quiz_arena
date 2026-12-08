import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/main.dart';
import 'package:quiz_arena/screens/firebase_error_screen.dart';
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
      ('Create Account', 'Sign Up', 'Create Account'),
      ('Forgot Password?', 'Forgot Password', 'Reset Password'),
    ]) {
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(find.text(action), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);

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
