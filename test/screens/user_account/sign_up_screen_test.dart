import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/main.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/screens/user_account/sign_up.dart';

import '../../helpers/account_test_fakes.dart';

void main() {
  testWidgets('upgrades from Profile and keeps the guest UID', (tester) async {
    final sessions = StreamController<User?>();
    addTearDown(sessions.close);
    final repository = TestSessionRepository(sessions);
    final userService = TestAccountUserService(null);
    late AuthViewModel auth;
    await tester.pumpWidget(
      QuizArenaApp(
        initializeFirebase: () async {},
        createAuthViewModel: () => auth = AuthViewModel(
          authStateChanges: sessions.stream,
          authRepository: repository,
          userService: userService,
        ),
      ),
    );
    final guest = TestAccountUser(isAnonymous: true);
    sessions.add(guest);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();

    final createAccount = find.widgetWithText(FilledButton, 'Create Account');
    final upgradeAccount = find.widgetWithText(FilledButton, 'Upgrade Account');
    await tester.tap(createAccount);
    await tester.pumpAndSettle();
    expect(
      tester.widget<SignUpScreen>(find.byType(SignUpScreen)).isGuestUpgrade,
      isTrue,
    );
    expect(find.text('Upgrade Your Account'), findsOneWidget);
    expect(find.text('Keep your existing progress'), findsOneWidget);
    expect(upgradeAccount, findsOneWidget);
    expect(createAccount, findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(auth.currentUser, same(guest));

    await tester.tap(find.widgetWithText(OutlinedButton, 'Logout'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: createAccount),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SignUpScreen), findsOneWidget);
    expect(find.text('Upgrade Your Account'), findsOneWidget);
    expect(find.text('Nickname'), findsOneWidget);
    expect(repository.logoutCalls, 0);

    await tester.tap(upgradeAccount);
    await tester.pumpAndSettle();
    expect(find.text('Please enter a nickname.'), findsOneWidget);
    expect(find.text('Please enter an email address.'), findsOneWidget);
    expect(repository.upgradeCalls, 0);

    final fields = find.byType(TextFormField);
    const email = 'upgraded@example.com';
    await tester.enterText(fields.at(0), 'QuizGuest');
    await tester.enterText(fields.at(1), email);
    await tester.enterText(fields.at(2), 'password123');
    await tester.enterText(fields.at(3), 'password123');
    await tester.ensureVisible(upgradeAccount);
    await tester.tap(upgradeAccount);
    await tester.pump();
    expect(auth.isLoading, isTrue);
    expect(
      await auth.upgradeGuestAccount(
        nickname: 'QuizGuest',
        email: email,
        password: 'password123',
      ),
      isFalse,
    );
    expect(repository.upgradeCalls, 1);
    repository.upgradeResult.completeError(
      FirebaseAuthException(code: 'credential-already-in-use'),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('This email is associated with another account.'),
      findsOneWidget,
    );
    expect(auth.currentUser, same(guest));
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    repository.upgradeResult = Completer<UserCredential>();
    await tester.tap(upgradeAccount);
    repository.upgradeResult.complete(
      TestAccountCredential(TestAccountUser(email: email)),
    );
    await tester.pumpAndSettle();
    expect(auth.currentUser?.uid, guest.uid);
    expect(auth.isGuest, isFalse);
    expect(repository.logoutCalls, 0);
    expect(find.widgetWithText(AppBar, 'Profile'), findsOneWidget);
    expect(find.text('Account created successfully.'), findsOneWidget);
    expect(find.text('Registered'), findsOneWidget);
    expect(find.text('QuizGuest'), findsOneWidget);
    expect(find.text(email), findsOneWidget);
    expect(createAccount, findsNothing);
    expect(find.widgetWithText(FilledButton, 'Edit Profile'), findsOneWidget);
    expect(
      await auth.upgradeGuestAccount(
        nickname: 'QuizGuest',
        email: email,
        password: 'password123',
      ),
      isFalse,
    );
    expect(repository.upgradeCalls, 2);
  });

  testWidgets('signup saves a nickname and opens the player profile', (
    tester,
  ) async {
    final sessions = StreamController<User?>();
    addTearDown(sessions.close);
    final repository = TestSessionRepository(sessions);
    final userService = TestAccountUserService(null);
    await tester.pumpWidget(
      QuizArenaApp(
        initializeFirebase: () async {},
        createAuthViewModel: () => AuthViewModel(
          authStateChanges: sessions.stream,
          authRepository: repository,
          userService: userService,
        ),
      ),
    );
    sessions.add(null);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'NewPlayer');
    await tester.enterText(fields.at(1), 'newplayer@example.com');
    await tester.enterText(fields.at(2), 'secret123');
    await tester.enterText(fields.at(3), 'secret123');
    final submit = find.widgetWithText(FilledButton, 'Create Account');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();

    expect(repository.registerCalls, 1);
    expect(userService.profile?.uid, 'test-player');
    expect(find.text('NewPlayer'), findsOneWidget);
    expect(find.text('newplayer@example.com'), findsOneWidget);
  });

  testWidgets('toggles each password field independently', (tester) async {
    await tester.pumpWidget(
      QuizArenaApp(
        initializeFirebase: () async {},
        createAuthViewModel: signedOutAuth,
      ),
    );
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
}
