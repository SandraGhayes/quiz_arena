import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/main.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/screens/home_screen.dart';
import 'package:quiz_arena/screens/user_account/complete_profile_screen.dart';

import '../../helpers/account_test_fakes.dart';

void main() {
  for (final upgrade in [false, true]) {
    final operation = upgrade ? 'account linking' : 'registration';
    testWidgets('retries saving a profile after $operation succeeds', (
      tester,
    ) async {
      final sessions = StreamController<User?>();
      addTearDown(sessions.close);
      final repository = TestSessionRepository(sessions);
      final userService = TestAccountUserService(null)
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
      sessions.add(upgrade ? TestAccountUser(isAnonymous: true) : null);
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
          TestAccountCredential(TestAccountUser(email: 'new@example.com')),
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
}
