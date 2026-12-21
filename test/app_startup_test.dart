import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/main.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/screens/firebase_error_screen.dart';
import 'package:quiz_arena/screens/home_screen.dart';
import 'package:quiz_arena/screens/pass_and_play/pass_and_play_setup_screen.dart';
import 'package:quiz_arena/screens/user_account/login_screen.dart';
import 'package:quiz_arena/screens/user_account/sign_up.dart';

import 'helpers/account_test_fakes.dart';

void main() {
  testWidgets('keeps the splash visible for two seconds on fast startup', (
    tester,
  ) async {
    final initialization = Completer<void>();
    await tester.pumpWidget(
      QuizArenaApp(
        initializeFirebase: () => initialization.future,
        createAuthViewModel: signedOutAuth,
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final logo = tester.widget<Image>(find.byType(Image));
    expect(
      (logo.image as AssetImage).assetName,
      'assets/images/quiz_arena_logo.png',
    );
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
      QuizArenaApp(
        initializeFirebase: () => initialization.future,
        createAuthViewModel: signedOutAuth,
      ),
    );

    await tester.pump(const Duration(seconds: 3));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);

    initialization.complete();
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('waits for a saved session and routes on auth changes', (
    tester,
  ) async {
    var cancellations = 0;
    final sessions = StreamController<User?>(onCancel: () => cancellations++);
    addTearDown(sessions.close);
    final repository = TestSessionRepository(sessions);
    late AuthViewModel auth;
    await tester.pumpWidget(
      QuizArenaApp(
        initializeFirebase: () async {},
        createAuthViewModel: () => auth = AuthViewModel(
          authStateChanges: sessions.stream,
          authRepository: repository,
          userService: TestAccountUserService(savedTestProfile),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.byType(HomeScreen), findsNothing);

    sessions.add(TestAccountUser());
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();

    final logout = find.byType(OutlinedButton);
    final confirmLogout = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(FilledButton, 'Logout'),
    );
    await tester.ensureVisible(logout);
    await tester.tap(logout);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repository.logoutCalls, 0);
    expect(find.widgetWithText(AppBar, 'Profile'), findsOneWidget);

    await tester.tap(logout);
    await tester.pumpAndSettle();
    await tester.tap(confirmLogout);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.widget<OutlinedButton>(logout).onPressed, isNull);
    expect(await auth.logout(), isFalse);
    expect(repository.logoutCalls, 1);

    repository.logoutResult.completeError(StateError('Test logout failure'));
    await tester.pumpAndSettle();
    expect(find.text('Could not log out. Please try again.'), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Profile'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    repository.logoutResult = Completer<void>();
    await tester.tap(logout);
    await tester.pumpAndSettle();
    await tester.tap(confirmLogout);
    repository.logoutResult.complete();
    await tester.pumpAndSettle();
    final login = find.byType(LoginScreen);
    expect(login, findsOneWidget);
    expect(repository.logoutCalls, 2);
    expect(Navigator.of(tester.element(login)).canPop(), isFalse);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(login, findsOneWidget);
    expect(find.byType(HomeScreen, skipOffstage: false), findsNothing);
    expect(find.widgetWithText(AppBar, 'Profile'), findsNothing);

    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();
    expect(find.byType(SignUpScreen), findsOneWidget);

    sessions.add(TestAccountUser());
    await tester.pumpAndSettle();
    final home = find.byType(HomeScreen);
    expect(home, findsOneWidget);
    expect(find.byType(SignUpScreen), findsNothing);
    expect(Navigator.of(tester.element(home)).canPop(), isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(cancellations, 1);
  });

  testWidgets('shows the startup error and retries Firebase initialization', (
    tester,
  ) async {
    final firstAttempt = Completer<void>();
    final retry = Completer<void>();
    var attempts = 0;
    await tester.pumpWidget(
      QuizArenaApp(
        createAuthViewModel: signedOutAuth,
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
}
