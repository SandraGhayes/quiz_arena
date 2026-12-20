import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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
              ],
            ),
          ),
        ),
      ),
    );
  }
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
