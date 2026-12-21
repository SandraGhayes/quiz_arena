import 'package:flutter/material.dart';

import '../models/app_settings.dart';
import '../services/settings_store.dart';

/// The view-model behind the Settings screen. It also supplies the theme
/// mode to the whole app. Created once in main.dart, after the saved
/// settings were read, so the first frame already has the right theme.
class SettingsProvider extends ChangeNotifier {
  final SettingsStore _store;
  AppSettings _settings;

  /// Set when the last save failed. The change still applies for this run.
  bool saveFailed = false;

  SettingsProvider({
    required this._store,
    this._settings = const AppSettings(),
  });

  /// Reads the saved settings. A broken store gives the default settings
  /// instead of stopping the app from starting.
  static Future<SettingsProvider> load(SettingsStore store) async {
    AppSettings settings;
    try {
      settings = await store.load();
    } catch (error) {
      debugPrint('Could not read the saved settings: $error');
      settings = const AppSettings();
    }
    return SettingsProvider(store: store, settings: settings);
  }

  AppSettings get settings => _settings;

  ThemeMode get themeMode => _settings.themeMode;

  Future<void> setThemeMode(ThemeMode mode) =>
      update((s) => s.copyWith(themeMode: mode));

  Future<void> setSoundEffects(bool on) =>
      update((s) => s.copyWith(soundEffects: on));

  Future<void> setReadAloud(bool on) =>
      update((s) => s.copyWith(readAloud: on));

  Future<void> setSpeechRate(double rate) =>
      update((s) => s.copyWith(speechRate: rate.clamp(0.0, 1.0)));

  Future<void> setVoiceAnswers(bool on) =>
      update((s) => s.copyWith(voiceAnswers: on));

  Future<void> setNotifyChallenges(bool on) =>
      update((s) => s.copyWith(notifyChallenges: on));

  Future<void> setNotifyResults(bool on) =>
      update((s) => s.copyWith(notifyResults: on));

  Future<void> setDailyReminder(bool on) =>
      update((s) => s.copyWith(dailyReminder: on));

  Future<void> setStreakReminder(bool on) =>
      update((s) => s.copyWith(streakReminder: on));

  Future<void> setReminderTime(TimeOfDay time) =>
      update((s) => s.copyWith(reminderMinutes: time.hour * 60 + time.minute));

  /// Applies the change at once, then saves it. The screen never waits for
  /// the disk.
  Future<void> update(AppSettings Function(AppSettings) change) async {
    AppSettings next = change(_settings);
    if (next == _settings) {
      return;
    }
    _settings = next;
    notifyListeners();
    try {
      await _store.save(next);
      saveFailed = false;
    } catch (error) {
      debugPrint('Could not save the settings: $error');
      saveFailed = true;
      notifyListeners();
    }
  }
}
