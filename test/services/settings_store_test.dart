import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/app_settings.dart';
import 'package:quiz_arena/services/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    // A fresh, empty fake storage for every test.
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  group('PreferencesSettingsStore', () {
    test('an empty store gives the default settings', () async {
      final store = PreferencesSettingsStore();

      expect(await store.load(), const AppSettings());
    });

    test('saved settings are read back on the next launch', () async {
      const chosen = AppSettings(
        themeMode: ThemeMode.dark,
        soundEffects: false,
        readAloud: true,
        speechRate: 0.8,
        voiceAnswers: false,
        notifyChallenges: false,
        notifyResults: false,
        dailyReminder: false,
        streakReminder: false,
        reminderMinutes: 7 * 60 + 30,
      );
      await PreferencesSettingsStore().save(chosen);

      // A new store object stands for the app being started again.
      final loaded = await PreferencesSettingsStore().load();

      expect(loaded, chosen);
    });

    test('an unknown theme name falls back to following the system', () async {
      await SharedPreferencesAsync().setString(
        PreferencesSettingsStore.themeKey,
        'neon',
      );

      final loaded = await PreferencesSettingsStore().load();

      expect(loaded.themeMode, ThemeMode.system);
    });

    test('out-of-range numbers are brought back into range', () async {
      final prefs = SharedPreferencesAsync();
      await prefs.setDouble(PreferencesSettingsStore.speechRateKey, 7);
      await prefs.setInt(PreferencesSettingsStore.reminderKey, 5000);

      final loaded = await PreferencesSettingsStore().load();

      expect(loaded.speechRate, 1.0);
      expect(loaded.reminderMinutes, 24 * 60 - 1);
    });
  });
}
