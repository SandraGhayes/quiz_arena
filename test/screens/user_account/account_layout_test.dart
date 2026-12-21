import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/main.dart';
import 'package:quiz_arena/providers/profile_provider.dart';
import 'package:quiz_arena/screens/user_account/edit_profile_screen.dart';
import 'package:quiz_arena/screens/user_account/sign_up.dart';

import '../../helpers/account_test_fakes.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('signup works on a small phone in ${brightness.name} mode', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 480);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.pumpWidget(
        QuizArenaApp(
          initializeFirebase: () async {},
          createAuthViewModel: signedOutAuth,
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      final signupLink = find.widgetWithText(TextButton, 'Create Account');
      await tester.ensureVisible(signupLink);
      await tester.tap(signupLink);
      await tester.pumpAndSettle();
      final screen = find.byType(SignUpScreen);
      final button = find.widgetWithText(FilledButton, 'Create Account');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();

      expect(Theme.of(tester.element(screen)).brightness, brightness);
      expect(button.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in [const Size(320, 480), const Size(900, 850)]) {
    testWidgets('edit profile save button is reachable at ${size.width}px', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      final profile = ProfileProvider(
        userService: TestAccountUserService(savedTestProfile),
      );
      addTearDown(profile.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: profile,
          child: const MaterialApp(
            home: EditProfileScreen(
              nickname: 'QuizMaster',
              email: 'player@example.com',
            ),
          ),
        ),
      );

      final nickname = find.byType(TextFormField).first;
      final save = find.widgetWithText(FilledButton, 'Save Changes');
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();

      expect(tester.getSize(nickname).width, lessThanOrEqualTo(420));
      expect(tester.getCenter(nickname).dx, closeTo(size.width / 2, 1));
      expect(save.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
