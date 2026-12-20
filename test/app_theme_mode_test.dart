import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/main.dart';
import 'package:quiz_arena/models/app_settings.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/providers/settings_provider.dart';
import 'package:quiz_arena/screens/user_account/login_screen.dart';
import 'package:quiz_arena/theme/app_theme.dart';

import 'helpers/memory_settings_store.dart';

AuthViewModel _signedOutAuth() =>
    AuthViewModel(authStateChanges: Stream<User?>.value(null));

Future<void> _pumpApp(WidgetTester tester, SettingsProvider settings) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<SettingsProvider>.value(
      value: settings,
      child: QuizArenaApp(
        initializeFirebase: () async {},
        createAuthViewModel: _signedOutAuth,
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
}

Brightness _brightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(LoginScreen))).brightness;

void main() {
  testWidgets('the saved dark mode is used from the first screen', (
    tester,
  ) async {
    final settings = SettingsProvider(
      store: MemorySettingsStore(),
      settings: const AppSettings(themeMode: ThemeMode.dark),
    );

    await _pumpApp(tester, settings);

    expect(_brightness(tester), Brightness.dark);
  });

  testWidgets('the saved light mode wins over a dark system', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final settings = SettingsProvider(
      store: MemorySettingsStore(),
      settings: const AppSettings(themeMode: ThemeMode.light),
    );

    await _pumpApp(tester, settings);

    expect(_brightness(tester), Brightness.light);
  });

  testWidgets('system mode follows the device', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final settings = SettingsProvider(store: MemorySettingsStore());

    await _pumpApp(tester, settings);

    expect(_brightness(tester), Brightness.dark);
  });

  testWidgets('changing the mode restyles the open app at once', (
    tester,
  ) async {
    final settings = SettingsProvider(
      store: MemorySettingsStore(),
      settings: const AppSettings(themeMode: ThemeMode.light),
    );
    await _pumpApp(tester, settings);
    expect(_brightness(tester), Brightness.light);

    await settings.setThemeMode(ThemeMode.dark);
    await tester.pumpAndSettle();

    expect(_brightness(tester), Brightness.dark);
    final context = tester.element(find.byType(LoginScreen));
    expect(
      Theme.of(context).colorScheme.primary,
      AppTheme.dark.colorScheme.primary,
    );
  });

  testWidgets('without a SettingsProvider the app still starts', (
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

    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
