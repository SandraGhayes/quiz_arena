import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/main.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/screens/home_screen.dart';
import 'package:quiz_arena/screens/user_account/login_screen.dart';
import 'package:quiz_arena/services/auth_service.dart';

void main() {
  testWidgets('validates password reset and keeps account existence private', (
    tester,
  ) async {
    final repository = _TestResetRepository();
    await tester.pumpWidget(
      QuizArenaApp(
        initializeFirebase: () async {},
        createAuthViewModel: () => AuthViewModel(
          authStateChanges: Stream<User?>.value(null),
          authRepository: repository,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Forgot Password?'));
    await tester.pumpAndSettle();
    final sendLink = find.widgetWithText(FilledButton, 'Send Reset Link');
    final email = find.byType(TextFormField);

    await tester.tap(sendLink);
    await tester.pumpAndSettle();
    expect(find.text('Please enter your email.'), findsOneWidget);

    await tester.enterText(email, 'invalid');
    await tester.tap(sendLink);
    await tester.pumpAndSettle();
    expect(find.text('Please enter a valid email address.'), findsOneWidget);
    expect(repository.email, isNull);

    await tester.enterText(email, '  player@example.com  ');
    await tester.tap(sendLink);
    await tester.pump();
    expect(repository.email, 'player@example.com');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    repository.result.completeError(
      FirebaseAuthException(code: 'network-request-failed'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Please check your internet connection.'), findsOneWidget);

    repository.result = Completer<void>();
    await tester.tap(sendLink);
    repository.result.completeError(
      FirebaseAuthException(code: 'user-not-found'),
    );
    await tester.pumpAndSettle();
    const confirmation =
        'If an account exists with this email, you will receive a password reset link.';
    expect(find.text(confirmation), findsOneWidget);

    repository.result = Completer<void>();
    await tester.tap(sendLink);
    repository.result.complete();
    await tester.pumpAndSettle();
    expect(find.text(confirmation), findsOneWidget);

    await tester.tap(find.text('Back to Login'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
  });
}

class _TestResetRepository extends AuthRepository {
  String? email;
  Completer<void> result = Completer<void>();

  @override
  Future<void> resetPassword({required String email}) {
    this.email = email;
    return result.future;
  }
}
