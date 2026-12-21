import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/main.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/screens/home_screen.dart';
import 'package:quiz_arena/services/user_service.dart';

import '../../helpers/account_test_fakes.dart';

void main() {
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
    sessions.add(TestAccountUser());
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

    final service = auth.profileProvider.userService as TestAccountUserService;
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
    sessions.add(TestAccountUser());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('NewName'), findsOneWidget);
  });
}

class _TestAuthViewModel extends AuthViewModel {
  _TestAuthViewModel(Stream<User?> sessions)
    : super(
        authStateChanges: sessions,
        userService: TestAccountUserService(savedTestProfile),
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
