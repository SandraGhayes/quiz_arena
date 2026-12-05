import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/main.dart';
import 'package:quiz_arena/screens/firebase_error_screen.dart';
import 'package:quiz_arena/screens/home_screen.dart';
import 'package:quiz_arena/screens/pass_and_play/pass_and_play_setup_screen.dart';

void main() {
  testWidgets('opens home after Firebase initialization completes', (
    tester,
  ) async {
    final initialization = Completer<void>();
    await tester.pumpWidget(
      QuizArenaApp(initializeFirebase: () => initialization.future),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);

    initialization.complete();
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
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
    await tester.pumpAndSettle();

    expect(find.byType(FirebaseErrorScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    expect(find.textContaining('Test initialization failure'), findsNothing);

    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(attempts, 2);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    retry.complete();
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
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
    await tester.pumpAndSettle();

    await tester.tap(find.text('Play offline'));
    await tester.pumpAndSettle();

    expect(find.byType(PassAndPlaySetupScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byType(FirebaseErrorScreen), findsOneWidget);
  });
}
