import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/app_settings.dart';
import 'package:quiz_arena/providers/settings_provider.dart';
import 'package:quiz_arena/screens/settings/settings_screen.dart';
import 'package:quiz_arena/theme/app_theme.dart';

import '../../helpers/memory_settings_store.dart';

/// The settings screen inside an app that restyles itself like the real
/// one: its theme mode comes from the SettingsProvider.
Widget _app(SettingsProvider settings) {
  return ChangeNotifierProvider<SettingsProvider>.value(
    value: settings,
    child: Consumer<SettingsProvider>(
      builder: (context, settings, child) => MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: settings.themeMode,
        home: const SettingsScreen(),
      ),
    ),
  );
}

Brightness _brightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(SettingsScreen))).brightness;

void main() {
  testWidgets('shows the saved theme as the selected button', (tester) async {
    final settings = SettingsProvider(
      store: MemorySettingsStore(),
      settings: const AppSettings(themeMode: ThemeMode.dark),
    );

    await tester.pumpWidget(_app(settings));

    final buttons = tester.widget<SegmentedButton<ThemeMode>>(
      find.byKey(const ValueKey('themeModeButtons')),
    );
    expect(buttons.selected, {ThemeMode.dark});
  });

  testWidgets('tapping Dark switches the whole app to the dark theme', (
    tester,
  ) async {
    final settings = SettingsProvider(
      store: MemorySettingsStore(),
      settings: const AppSettings(themeMode: ThemeMode.light),
    );
    await tester.pumpWidget(_app(settings));
    expect(_brightness(tester), Brightness.light);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(settings.themeMode, ThemeMode.dark);
    expect(_brightness(tester), Brightness.dark);
  });

  testWidgets('tapping Light after Dark switches back', (tester) async {
    final settings = SettingsProvider(
      store: MemorySettingsStore(),
      settings: const AppSettings(themeMode: ThemeMode.light),
    );
    await tester.pumpWidget(_app(settings));

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();

    expect(settings.themeMode, ThemeMode.light);
    expect(_brightness(tester), Brightness.light);
  });

  testWidgets('the chosen theme is still there after a restart', (
    tester,
  ) async {
    final store = MemorySettingsStore();
    final first = await SettingsProvider.load(store);
    await tester.pumpWidget(_app(first));
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    // A new provider reading the same store stands for the next launch.
    final second = await SettingsProvider.load(store);
    await tester.pumpWidget(_app(second));

    expect(second.themeMode, ThemeMode.dark);
    expect(_brightness(tester), Brightness.dark);
  });

  testWidgets('the sound switch turns sound effects off and on', (
    tester,
  ) async {
    final store = MemorySettingsStore();
    final settings = SettingsProvider(store: store);
    await tester.pumpWidget(_app(settings));
    final soundSwitch = find.byKey(const ValueKey('soundSwitch'));
    expect(tester.widget<SwitchListTile>(soundSwitch).value, isTrue);

    await tester.tap(soundSwitch);
    await tester.pump();

    expect(tester.widget<SwitchListTile>(soundSwitch).value, isFalse);
    expect(store.saved.soundEffects, isFalse);

    await tester.tap(soundSwitch);
    await tester.pump();

    expect(settings.settings.soundEffects, isTrue);
  });

  testWidgets('warns when the choices cannot be saved', (tester) async {
    final store = MemorySettingsStore()..failSaving = true;
    final settings = SettingsProvider(store: store);
    await tester.pumpWidget(_app(settings));
    expect(find.textContaining('could not be saved'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('soundSwitch')));
    await tester.pumpAndSettle();

    expect(find.textContaining('could not be saved'), findsOneWidget);
  });

  testWidgets('fits a small phone in landscape without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _app(SettingsProvider(store: MemorySettingsStore())),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Sound effects'), findsOneWidget);
  });
}
