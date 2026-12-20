import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/app_settings.dart';
import 'package:quiz_arena/providers/notification_coordinator.dart';
import 'package:quiz_arena/providers/settings_provider.dart';
import 'package:quiz_arena/screens/settings/settings_screen.dart';
import 'package:quiz_arena/theme/app_theme.dart';

import '../../helpers/memory_settings_store.dart';
import '../../helpers/notification_fakes.dart';

class _Setup {
  final service = FakeNotificationService();
  final store = MemoryNotificationStateStore();
  late final SettingsProvider settings;
  late final NotificationCoordinator coordinator;

  _Setup([AppSettings initial = const AppSettings()]) {
    settings = SettingsProvider(
      store: MemorySettingsStore(),
      settings: initial,
    );
    coordinator = NotificationCoordinator(
      service: service,
      store: store,
      settings: settings,
    );
  }

  Future<void> pump(WidgetTester tester, {bool withCoordinator = true}) async {
    tester.view.physicalSize = const Size(500, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
          if (withCoordinator)
            ChangeNotifierProvider<NotificationCoordinator>.value(
              value: coordinator,
            ),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const SettingsScreen()),
      ),
    );
  }
}

void main() {
  testWidgets('every kind has a switch that is saved', (tester) async {
    final setup = _Setup();
    await setup.pump(tester);

    for (final key in [
      'notifyChallengesSwitch',
      'notifyResultsSwitch',
      'dailyReminderSwitch',
      'streakReminderSwitch',
    ]) {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }

    final saved = setup.settings.settings;
    expect(saved.notifyChallenges, isFalse);
    expect(saved.notifyResults, isFalse);
    expect(saved.dailyReminder, isFalse);
    expect(saved.streakReminder, isFalse);
  });

  testWidgets('shows the reminder time', (tester) async {
    final setup = _Setup(const AppSettings(reminderMinutes: 7 * 60 + 5));
    await setup.pump(tester);

    expect(find.text('7:05 AM'), findsOneWidget);
  });

  testWidgets('the reminder time can be changed', (tester) async {
    final setup = _Setup();
    await setup.pump(tester);

    await tester.tap(find.byKey(const ValueKey('reminderTimeTile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.keyboard_outlined));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '7');
    await tester.enterText(fields.at(1), '30');
    await tester.tap(find.text('AM'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(setup.settings.settings.reminderMinutes, 7 * 60 + 30);
  });

  testWidgets('cancelling the time picker changes nothing', (tester) async {
    final setup = _Setup();
    await setup.pump(tester);

    await tester.tap(find.byKey(const ValueKey('reminderTimeTile')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(setup.settings.settings.reminderMinutes, 18 * 60);
  });

  testWidgets('the time cannot be changed when the reminder is off', (
    tester,
  ) async {
    final setup = _Setup(const AppSettings(dailyReminder: false));
    await setup.pump(tester);

    await tester.tap(find.byKey(const ValueKey('reminderTimeTile')));
    await tester.pumpAndSettle();

    expect(find.byType(TimePickerDialog), findsNothing);
  });

  testWidgets('warns when the phone blocks notifications', (tester) async {
    final setup = _Setup();
    setup.service.allowed = false;
    setup.service.grantWhenAsked = false;
    await setup.coordinator.start('bob');
    await setup.pump(tester);

    expect(find.byKey(const ValueKey('notificationsBlocked')), findsOneWidget);
  });

  testWidgets('no warning when they are allowed', (tester) async {
    final setup = _Setup();
    await setup.coordinator.start('bob');
    await setup.pump(tester);

    expect(find.byKey(const ValueKey('notificationsBlocked')), findsNothing);
  });

  testWidgets('the test button shows a notification', (tester) async {
    final setup = _Setup();
    await setup.coordinator.start('bob');
    await setup.pump(tester);

    await tester.tap(find.byKey(const ValueKey('testNotificationButton')));
    await tester.pumpAndSettle();

    expect(setup.service.shown, hasLength(1));
  });

  testWidgets('explains that friend alerts need the app to be running', (
    tester,
  ) async {
    final setup = _Setup();
    await setup.pump(tester);

    expect(find.textContaining('while the app is running'), findsOneWidget);
  });

  testWidgets('works without the notification system', (tester) async {
    final setup = _Setup();
    await setup.pump(tester, withCoordinator: false);

    expect(find.byKey(const ValueKey('testNotificationButton')), findsNothing);
    expect(find.byKey(const ValueKey('dailyReminderSwitch')), findsOneWidget);
  });
}
