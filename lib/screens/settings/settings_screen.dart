import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/notification_coordinator.dart';
import '../../providers/settings_provider.dart';
import '../../theme/app_spacing.dart';

/// The choices a player makes once and keeps: theme, sound and, later in
/// this screen, voice and notifications. Every change applies at once and is
/// saved on the phone.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final SettingsProvider settings = context.watch<SettingsProvider>();
    final NotificationCoordinator? notifications =
        Provider.of<NotificationCoordinator?>(context);
    final spacing = context.spacing;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: spacing.contentWidth),
            child: ListView(
              padding: EdgeInsets.symmetric(vertical: spacing.lg),
              children: [
                if (settings.saveFailed)
                  Padding(
                    padding: EdgeInsets.all(spacing.lg),
                    child: Text(
                      'Your choices could not be saved on this device. '
                      'They will be lost when the app closes.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.error,
                      ),
                    ),
                  ),
                _SectionTitle('Appearance'),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: spacing.lg),
                  child: SegmentedButton<ThemeMode>(
                    key: const ValueKey('themeModeButtons'),
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto),
                        label: Text('System'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode),
                        label: Text('Light'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode),
                        label: Text('Dark'),
                      ),
                    ],
                    selected: {settings.themeMode},
                    onSelectionChanged: (selection) =>
                        settings.setThemeMode(selection.first),
                  ),
                ),
                SizedBox(height: spacing.xl),
                _SectionTitle('Sound'),
                SwitchListTile(
                  key: const ValueKey('soundSwitch'),
                  title: const Text('Sound effects'),
                  subtitle: const Text('Countdown, right and wrong answers'),
                  value: settings.settings.soundEffects,
                  onChanged: settings.setSoundEffects,
                ),
                SizedBox(height: spacing.xl),
                _SectionTitle('Notifications'),
                SwitchListTile(
                  key: const ValueKey('notifyChallengesSwitch'),
                  title: const Text('Challenges from friends'),
                  value: settings.settings.notifyChallenges,
                  onChanged: settings.setNotifyChallenges,
                ),
                SwitchListTile(
                  key: const ValueKey('notifyResultsSwitch'),
                  title: const Text('Challenge results'),
                  value: settings.settings.notifyResults,
                  onChanged: settings.setNotifyResults,
                ),
                SwitchListTile(
                  key: const ValueKey('dailyReminderSwitch'),
                  title: const Text('Daily challenge reminder'),
                  value: settings.settings.dailyReminder,
                  onChanged: settings.setDailyReminder,
                ),
                ListTile(
                  key: const ValueKey('reminderTimeTile'),
                  enabled: settings.settings.dailyReminder,
                  title: const Text('Reminder time'),
                  trailing: Text(
                    settings.settings.reminderTime.format(context),
                  ),
                  onTap: () async {
                    TimeOfDay? picked = await showTimePicker(
                      context: context,
                      initialTime: settings.settings.reminderTime,
                    );
                    if (picked != null) {
                      await settings.setReminderTime(picked);
                    }
                  },
                ),
                SwitchListTile(
                  key: const ValueKey('streakReminderSwitch'),
                  title: const Text('Streak reminder'),
                  subtitle: const Text('At 8 pm, if your streak is in danger'),
                  value: settings.settings.streakReminder,
                  onChanged: settings.setStreakReminder,
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    spacing.lg,
                    0,
                    spacing.lg,
                    spacing.md,
                  ),
                  child: Text(
                    'Reminders work even when the app is closed. Friend '
                    'challenges and results arrive while the app is running.',
                    style: textTheme.bodySmall,
                  ),
                ),
                if (notifications?.permissionBlocked ?? false)
                  Padding(
                    padding: EdgeInsets.all(spacing.lg),
                    child: Text(
                      'Notifications are blocked for this app. Allow them in '
                      'your phone settings.',
                      key: const ValueKey('notificationsBlocked'),
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.error,
                      ),
                    ),
                  ),
                if (notifications != null)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: spacing.lg),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        key: const ValueKey('testNotificationButton'),
                        onPressed: notifications.sendTest,
                        icon: const Icon(Icons.notifications_active_outlined),
                        label: const Text('Send a test notification'),
                      ),
                    ),
                  ),
                SizedBox(height: spacing.xl),
                _SectionTitle('Voice'),
                SwitchListTile(
                  key: const ValueKey('readAloudSwitch'),
                  title: const Text('Read questions aloud'),
                  subtitle: const Text(
                    'Reads each question and its answers when it appears. '
                    'The timer keeps running.',
                  ),
                  value: settings.settings.readAloud,
                  onChanged: settings.setReadAloud,
                ),
                SwitchListTile(
                  key: const ValueKey('voiceAnswersSwitch'),
                  title: const Text('Answer by voice'),
                  subtitle: const Text(
                    'Shows a microphone button. Say A, B, C, D or the answer.',
                  ),
                  value: settings.settings.voiceAnswers,
                  onChanged: settings.setVoiceAnswers,
                ),
                ListTile(
                  title: const Text('Reading speed'),
                  subtitle: Slider(
                    key: const ValueKey('speechRateSlider'),
                    min: 0.2,
                    max: 1,
                    divisions: 8,
                    label: _rateName(settings.settings.speechRate),
                    value: settings.settings.speechRate.clamp(0.2, 1.0),
                    onChanged: settings.setSpeechRate,
                  ),
                  trailing: Text(_rateName(settings.settings.speechRate)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A word for the reading speed, so the slider means something.
String _rateName(double rate) {
  if (rate < 0.4) {
    return 'Slow';
  }
  if (rate < 0.7) {
    return 'Normal';
  }
  return 'Fast';
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        spacing.lg,
        spacing.sm,
        spacing.lg,
        spacing.sm,
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}
