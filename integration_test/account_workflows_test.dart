import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/main.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/screens/home_screen.dart';
import 'package:quiz_arena/screens/user_account/login_screen.dart';

import '../test/helpers/account_test_fakes.dart';

const email = 'player@example.com';
const password = 'quiz-password';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('registered player can edit, log out and sign back in', (
    tester,
  ) async {
    final repository = await _startApp(tester);

    await _tap(tester, find.text('Create Account'));
    await _submitSignup(tester, 'NewPlayer', 'Create Account');
    await _tap(tester, find.byTooltip('Profile'));
    expect(find.text('NewPlayer'), findsOneWidget);
    expect(find.text(email), findsOneWidget);

    await _tap(tester, find.text('Edit Profile'));
    await tester.enterText(find.byType(TextFormField).first, 'RenamedPlayer');
    await _tap(tester, find.text('Save Changes'));
    expect(find.text('RenamedPlayer'), findsOneWidget);

    await _tap(tester, find.widgetWithText(OutlinedButton, 'Logout'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Logout'));
    expect(find.byType(LoginScreen), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.first, email);
    await tester.enterText(fields.last, password);
    await _tap(tester, find.widgetWithText(FilledButton, 'Login'));
    await _tap(tester, find.byTooltip('Profile'));
    expect(find.text('RenamedPlayer'), findsOneWidget);
    expect(repository.registerCalls, 1);
    expect(repository.logoutCalls, 1);
  });

  testWidgets('guest reaches Profile and upgrades the same account', (
    tester,
  ) async {
    final repository = await _startApp(tester);
    final guest = TestAccountUser(isAnonymous: true);
    final guestButton = find.text('Continue as Guest');
    await tester.ensureVisible(guestButton);
    await tester.tap(guestButton);
    repository.guestResult.complete(TestAccountCredential(guest));
    repository.sessions.add(guest);
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);

    await _tap(tester, find.byTooltip('Profile'));
    expect(find.widgetWithText(Chip, 'Guest'), findsOneWidget);
    await _tap(tester, find.widgetWithText(FilledButton, 'Create Account'));
    final upgraded = TestAccountUser(email: email);
    repository.upgradeResult.complete(TestAccountCredential(upgraded));
    await _submitSignup(tester, 'GuestPlayer', 'Upgrade Account');

    expect(find.widgetWithText(Chip, 'Registered'), findsOneWidget);
    expect(find.text('GuestPlayer'), findsOneWidget);
    expect(repository.upgradeCalls, 1);
    expect(repository.logoutCalls, 0);
    final context = tester.element(find.widgetWithText(AppBar, 'Profile'));
    expect(context.read<AuthViewModel>().currentUser?.uid, guest.uid);
  });
}

Future<_WorkflowRepository> _startApp(WidgetTester tester) async {
  final sessions = StreamController<User?>();
  addTearDown(sessions.close);
  final repository = _WorkflowRepository(sessions);
  repository.logoutResult.complete();
  await tester.pumpWidget(
    QuizArenaApp(
      initializeFirebase: () async {},
      createAuthViewModel: () => AuthViewModel(
        authStateChanges: sessions.stream,
        authRepository: repository,
        userService: TestAccountUserService(null),
      ),
    ),
  );
  sessions.add(null);
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
  return repository;
}

Future<void> _submitSignup(
  WidgetTester tester,
  String nickname,
  String button,
) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), nickname);
  await tester.enterText(fields.at(1), email);
  await tester.enterText(fields.at(2), password);
  await tester.enterText(fields.at(3), password);
  await _tap(tester, find.widgetWithText(FilledButton, button));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

class _WorkflowRepository extends TestSessionRepository {
  _WorkflowRepository(super.sessions);

  @override
  Future<UserCredential> login({
    required String email,
    required String password,
  }) async {
    final user = TestAccountUser(email: email);
    sessions.add(user);
    return TestAccountCredential(user);
  }
}
