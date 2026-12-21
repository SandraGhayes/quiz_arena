import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/app_settings.dart';
import 'package:quiz_arena/providers/settings_provider.dart';
import 'package:quiz_arena/screens/settings/settings_screen.dart';
import 'package:quiz_arena/theme/app_theme.dart';

import '../../helpers/memory_settings_store.dart';

Future<SettingsProvider> _pump(
  WidgetTester tester, {
  AppSettings settings = const AppSettings(),
}) async {
  tester.view.physicalSize = const Size(500, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final provider = SettingsProvider(
    store: MemorySettingsStore(),
    settings: settings,
  );
  await tester.pumpWidget(
    ChangeNotifierProvider<SettingsProvider>.value(
      value: provider,
      child: MaterialApp(theme: AppTheme.light, home: const SettingsScreen()),
    ),
  );
  return provider;
}

void main() {
  testWidgets('read aloud starts off and can be turned on', (tester) async {
    final settings = await _pump(tester);
    expect(settings.settings.readAloud, isFalse);

    await tester.tap(find.byKey(const ValueKey('readAloudSwitch')));
    await tester.pumpAndSettle();

    expect(settings.settings.readAloud, isTrue);
  });

  testWidgets('answer by voice can be turned off', (tester) async {
    final settings = await _pump(tester);
    expect(settings.settings.voiceAnswers, isTrue);

    await tester.tap(find.byKey(const ValueKey('voiceAnswersSwitch')));
    await tester.pumpAndSettle();

    expect(settings.settings.voiceAnswers, isFalse);
  });

  testWidgets('shows the saved reading speed as a word', (tester) async {
    await _pump(tester, settings: const AppSettings(speechRate: 0.2));

    expect(find.text('Slow'), findsWidgets);
  });

  testWidgets('moving the slider changes the reading speed', (tester) async {
    final settings = await _pump(tester);
    final before = settings.settings.speechRate;

    await tester.drag(
      find.byKey(const ValueKey('speechRateSlider')),
      const Offset(150, 0),
    );
    await tester.pumpAndSettle();

    expect(settings.settings.speechRate, greaterThan(before));
    expect(settings.settings.speechRate, lessThanOrEqualTo(1));
  });
}
