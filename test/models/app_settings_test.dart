import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/app_settings.dart';

void main() {
  group('AppSettings', () {
    test('starts with the documented defaults', () {
      const settings = AppSettings();

      expect(settings.themeMode, ThemeMode.system);
      expect(settings.soundEffects, isTrue);
      expect(settings.readAloud, isFalse);
      expect(settings.voiceAnswers, isTrue);
      expect(settings.dailyReminder, isTrue);
      expect(settings.reminderTime, const TimeOfDay(hour: 18, minute: 0));
    });

    test('copyWith changes only the given fields', () {
      const settings = AppSettings();

      final changed = settings.copyWith(themeMode: ThemeMode.dark);

      expect(changed.themeMode, ThemeMode.dark);
      expect(changed.soundEffects, settings.soundEffects);
      expect(changed.reminderMinutes, settings.reminderMinutes);
    });

    test('equal settings compare equal and differ after a change', () {
      expect(const AppSettings(), const AppSettings());
      expect(const AppSettings().hashCode, const AppSettings().hashCode);
      expect(
        const AppSettings() == const AppSettings(readAloud: true),
        isFalse,
      );
    });

    test('reminderTime turns minutes after midnight into a time', () {
      const settings = AppSettings(reminderMinutes: 7 * 60 + 5);

      expect(settings.reminderTime, const TimeOfDay(hour: 7, minute: 5));
    });
  });
}
