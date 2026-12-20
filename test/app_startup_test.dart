import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/main.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/screens/firebase_error_screen.dart';
import 'package:quiz_arena/screens/home_screen.dart';
import 'package:quiz_arena/screens/pass_and_play/pass_and_play_setup_screen.dart';
import 'package:quiz_arena/screens/user_account/login_screen.dart';
import 'package:quiz_arena/screens/user_account/complete_profile_screen.dart';
import 'package:quiz_arena/screens/user_account/sign_up.dart';
import 'package:quiz_arena/services/auth_service.dart';
import 'package:quiz_arena/services/pending_score_store.dart';
import 'package:quiz_arena/services/user_service.dart';

void main() {
  testWidgets('keeps the splash visible for two seconds on fast startup', (
    tester,
  ) async {
    final initialization = Completer<void>();
    await tester.pumpWidget(
      QuizArenaApp(
        initializeFirebase: () => initialization.future,
        createAuthViewModel: _signedOutAuth,
      ),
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
      QuizArenaApp(
        initializeFirebase: () => initialization.future,
        createAuthViewModel: _signedOutAuth,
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
    final repository = _TestSessionRepository(sessions);
    late AuthViewModel auth;
    await tester.pumpWidget(
      QuizArenaApp(
        initializeFirebase: () async {},
        createAuthViewModel: () => auth = AuthViewModel(
          authStateChanges: sessions.stream,
          authRepository: repository,
          userService: _TestUserService(_savedProfile),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.byType(HomeScreen), findsNothing);

    sessions.add(_TestUser());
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

    sessions.add(_TestUser());
    await tester.pumpAndSettle();
    final home = find.byType(HomeScreen);
    expect(home, findsOneWidget);
    expect(find.byType(SignUpScreen), findsNothing);
    expect(Navigator.of(tester.element(home)).canPop(), isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(cancellations, 1);
  });

  testWidgets('signs in as a guest with an empty form and logs out', (
    tester,
  ) async {
    final sessions = StreamController<User?>();
    addTearDown(sessions.close);
    final repository = _TestSessionRepository(sessions);
    late AuthViewModel auth;
    await tester.pumpWidget(
      Provider<PendingScoreStore>.value(
        value: _TestPendingScores(),
        child: QuizArenaApp(
          initializeFirebase: () async {},
          createAuthViewModel: () => auth = AuthViewModel(
            authStateChanges: sessions.stream,
            authRepository: repository,
            userService: _TestUserService(null),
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
    repository.guestResult.complete(_TestCredential());
    sessions.add(_TestUser(isAnonymous: true));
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

  testWidgets('upgrades from Profile and keeps the guest UID', (tester) async {
    final sessions = StreamController<User?>();
    addTearDown(sessions.close);
    final repository = _TestSessionRepository(sessions);
    final userService = _TestUserService(null);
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
    final guest = _TestUser(isAnonymous: true);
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
    repository.upgradeResult.complete(_TestCredential(_TestUser(email: email)));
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

  for (final upgrade in [false, true]) {
    final operation = upgrade ? 'account linking' : 'registration';
    testWidgets('retries saving a profile after $operation succeeds', (
      tester,
    ) async {
      final sessions = StreamController<User?>();
      addTearDown(sessions.close);
      final repository = _TestSessionRepository(sessions);
      final userService = _TestUserService(null)
        ..saveError = FirebaseException(
          plugin: 'cloud_firestore',
          code: 'unavailable',
        );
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
      sessions.add(upgrade ? _TestUser(isAnonymous: true) : null);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      if (upgrade) {
        await tester.tap(find.byTooltip('Profile'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'QuizGuest');
      await tester.enterText(fields.at(1), 'new@example.com');
      await tester.enterText(fields.at(2), 'password123');
      await tester.enterText(fields.at(3), 'password123');
      final create = find.widgetWithText(
        FilledButton,
        upgrade ? 'Upgrade Account' : 'Create Account',
      );
      await tester.ensureVisible(create);
      await tester.tap(create);
      if (upgrade) {
        repository.upgradeResult.complete(
          _TestCredential(_TestUser(email: 'new@example.com')),
        );
      }
      await tester.pumpAndSettle();
      expect(find.byType(CompleteProfileScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      expect(
        find.text('Please check your internet connection and try again.'),
        findsOneWidget,
      );

      userService.saveError = null;
      await tester.tap(find.widgetWithText(FilledButton, 'Save Profile'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(userService.profile?.nickname, 'QuizGuest');
      expect(repository.registerCalls, upgrade ? 0 : 1);
      expect(repository.upgradeCalls, upgrade ? 1 : 0);
    });
  }

  testWidgets('shows the startup error and retries Firebase initialization', (
    tester,
  ) async {
    final firstAttempt = Completer<void>();
    final retry = Completer<void>();
    var attempts = 0;
    await tester.pumpWidget(
      QuizArenaApp(
        createAuthViewModel: _signedOutAuth,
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
    await tester.pumpWidget(
      QuizArenaApp(
        initializeFirebase: () async {},
        createAuthViewModel: _signedOutAuth,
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

  testWidgets('toggles each password field independently', (tester) async {
    await tester.pumpWidget(
      QuizArenaApp(
        initializeFirebase: () async {},
        createAuthViewModel: _signedOutAuth,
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

  testWidgets('opens and closes the profile screens from Home', (tester) async {
    final sessions = StreamController<User?>();
    addTearDown(sessions.close);
    late _TestAuthViewModel auth;
    await tester.pumpWidget(
      QuizArenaApp(
        initializeFirebase: () async {},
        createAuthViewModel: () => auth = _TestAuthViewModel(sessions.stream),
      ),
    );
    sessions.add(null);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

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
    expect(find.byType(HomeScreen), findsNothing);
    sessions.add(_TestUser());
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Profile'), findsOneWidget);
    expect(find.text('QuizMaster'), findsOneWidget);
    expect(find.text('player@example.com'), findsOneWidget);
    expect(find.text('Registered'), findsOneWidget);
    expect(find.text('Logout'), findsOneWidget);
    expect(find.text('Total earned points'), findsOneWidget);
    expect(find.text('1,250'), findsOneWidget);
    expect(find.text('Member since'), findsOneWidget);
    expect(find.text('Dec 10, 2026'), findsOneWidget);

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
    await tester.enterText(fields.first, 'AnotherName');
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Profile'), findsOneWidget);
    expect(find.text('QuizMaster'), findsOneWidget);

    final service = auth.profileProvider.userService as _TestUserService;
    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();
    for (final (nickname, message) in [
      ('', 'Please enter a nickname.'),
      ('ab', 'Nickname must be between 3 and 15 characters.'),
      ('1234567890123456', 'Nickname must be between 3 and 15 characters.'),
      ('bad-name', 'Use only letters, numbers and _.'),
    ]) {
      await tester.enterText(fields.first, nickname);
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
    }
    expect(service.updateCalls, 0);

    service.saveError = const ProfileException(
      'This nickname is already taken.',
    );
    await tester.enterText(fields.first, 'NewName');
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(find.text('This nickname is already taken.'), findsOneWidget);
    expect(
      tester.widget<EditableText>(fields.first).controller.text,
      'NewName',
    );

    service.saveError = FirebaseException(
      plugin: 'cloud_firestore',
      code: 'unavailable',
    );
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(
      find.text('Please check your internet connection and try again.'),
      findsOneWidget,
    );

    service.saveError = null;
    service.updatePending = Completer<void>();
    await tester.tap(find.text('Save Changes'));
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
          .onPressed,
      isNull,
    );
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.widgetWithText(AppBar, 'Edit Profile'), findsOneWidget);
    expect(service.updateCalls, 3);
    service.updatePending!.complete();
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Profile'), findsOneWidget);
    expect(find.text('NewName'), findsOneWidget);
    expect(find.text('Profile updated successfully.'), findsOneWidget);

    sessions.add(null);
    await tester.pumpAndSettle();
    sessions.add(_TestUser());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('NewName'), findsOneWidget);
  });
}

AuthViewModel _signedOutAuth() =>
    AuthViewModel(authStateChanges: Stream<User?>.value(null));

class _TestUser extends Fake implements User {
  _TestUser({this.isAnonymous = false, String? email})
    : email = isAnonymous ? null : email ?? 'player@example.com';

  @override
  final String uid = 'test-player';

  @override
  final bool isAnonymous;

  @override
  final String? email;
}

class _TestCredential extends Fake implements UserCredential {
  _TestCredential([this.user]);

  @override
  final User? user;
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

class _TestSessionRepository extends AuthRepository {
  _TestSessionRepository(this.sessions);

  final StreamController<User?> sessions;
  Completer<UserCredential> guestResult = Completer<UserCredential>();
  Completer<UserCredential> upgradeResult = Completer<UserCredential>();
  Completer<void> logoutResult = Completer<void>();
  int guestLoginCalls = 0;
  int upgradeCalls = 0;
  int logoutCalls = 0;
  int registerCalls = 0;

  @override
  Future<UserCredential> register({
    required String email,
    required String password,
  }) async {
    registerCalls++;
    final user = _TestUser(email: email);
    sessions.add(user);
    return _TestCredential(user);
  }

  @override
  Future<UserCredential> loginAsGuest() {
    guestLoginCalls++;
    return guestResult.future;
  }

  @override
  Future<UserCredential> upgradeGuestAccount({
    required String email,
    required String password,
  }) {
    upgradeCalls++;
    return upgradeResult.future;
  }

  @override
  Future<void> logout() async {
    logoutCalls++;
    await logoutResult.future;
    sessions.add(null);
  }
}

class _TestAuthViewModel extends AuthViewModel {
  _TestAuthViewModel(Stream<User?> sessions)
    : super(
        authStateChanges: sessions,
        userService: _TestUserService(_savedProfile),
      );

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

final _savedProfile = UserProfile(
  uid: 'test-player',
  nickname: 'QuizMaster',
  nicknameLower: 'quizmaster',
  totalPoints: 1250,
  createdAt: DateTime(2026, 12, 10),
);

class _TestPendingScores extends PendingScoreStore {
  _TestPendingScores() : super(() async => throw UnimplementedError());

  @override
  Future<int> pendingPoints(String uid) async => uid == 'test-player' ? 420 : 0;
}

class _TestUserService extends UserService {
  _TestUserService(this.profile);

  UserProfile? profile;
  Object? saveError;
  Completer<void>? updatePending;
  int updateCalls = 0;

  @override
  Future<UserProfile?> getUser(
    String uid, {
    bool includeIncomplete = false,
  }) async => profile;

  @override
  Future<bool> isNicknameTaken(String nickname, {String? forUid}) async =>
      false;

  @override
  Future<void> createUser(String uid, String nickname) async {
    if (saveError case final error?) throw error;
    profile = UserProfile(
      uid: uid,
      nickname: nickname,
      nicknameLower: nickname.toLowerCase(),
    );
  }

  @override
  Future<UserProfile> updateNickname(String uid, String nickname) async {
    updateCalls++;
    if (saveError case final error?) throw error;
    await updatePending?.future;
    return profile = UserProfile(
      uid: uid,
      nickname: nickname,
      nicknameLower: nickname.toLowerCase(),
      createdAt: profile?.createdAt,
      totalPoints: profile?.totalPoints ?? 0,
    );
  }
}
