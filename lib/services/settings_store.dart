import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';

/// Saves and loads [AppSettings]. The provider talks to this interface, so
/// tests can use an in-memory store instead of the phone's storage.
abstract class SettingsStore {
  Future<AppSettings> load();

  Future<void> save(AppSettings settings);
}

/// Keeps the settings in SharedPreferences. It uses SharedPreferencesAsync,
/// the API the course recommends, so every read returns the latest value.
class PreferencesSettingsStore implements SettingsStore {
  final SharedPreferencesAsync _prefs;

  PreferencesSettingsStore([SharedPreferencesAsync? prefs])
    : _prefs = prefs ?? SharedPreferencesAsync();

  static const String themeKey = 'settings.themeMode';
  static const String soundKey = 'settings.soundEffects';
  static const String readAloudKey = 'settings.readAloud';
  static const String speechRateKey = 'settings.speechRate';
  static const String voiceAnswersKey = 'settings.voiceAnswers';
  static const String challengesKey = 'settings.notifyChallenges';
  static const String resultsKey = 'settings.notifyResults';
  static const String dailyKey = 'settings.dailyReminder';
  static const String streakKey = 'settings.streakReminder';
  static const String reminderKey = 'settings.reminderMinutes';

  @override
  Future<AppSettings> load() async {
    const defaults = AppSettings();
    String? themeName = await _prefs.getString(themeKey);
    double rate = await _prefs.getDouble(speechRateKey) ?? defaults.speechRate;
    int minutes = await _prefs.getInt(reminderKey) ?? defaults.reminderMinutes;

    return AppSettings(
      themeMode: themeFromName(themeName),
      soundEffects: await _prefs.getBool(soundKey) ?? defaults.soundEffects,
      readAloud: await _prefs.getBool(readAloudKey) ?? defaults.readAloud,
      speechRate: rate.clamp(0.0, 1.0),
      voiceAnswers:
          await _prefs.getBool(voiceAnswersKey) ?? defaults.voiceAnswers,
      notifyChallenges:
          await _prefs.getBool(challengesKey) ?? defaults.notifyChallenges,
      notifyResults: await _prefs.getBool(resultsKey) ?? defaults.notifyResults,
      dailyReminder: await _prefs.getBool(dailyKey) ?? defaults.dailyReminder,
      streakReminder:
          await _prefs.getBool(streakKey) ?? defaults.streakReminder,
      reminderMinutes: minutes.clamp(0, 24 * 60 - 1),
    );
  }

  @override
  Future<void> save(AppSettings settings) async {
    await _prefs.setString(themeKey, settings.themeMode.name);
    await _prefs.setBool(soundKey, settings.soundEffects);
    await _prefs.setBool(readAloudKey, settings.readAloud);
    await _prefs.setDouble(speechRateKey, settings.speechRate);
    await _prefs.setBool(voiceAnswersKey, settings.voiceAnswers);
    await _prefs.setBool(challengesKey, settings.notifyChallenges);
    await _prefs.setBool(resultsKey, settings.notifyResults);
    await _prefs.setBool(dailyKey, settings.dailyReminder);
    await _prefs.setBool(streakKey, settings.streakReminder);
    await _prefs.setInt(reminderKey, settings.reminderMinutes);
  }

  /// An unknown or missing name falls back to following the system.
  static ThemeMode themeFromName(String? name) {
    for (ThemeMode mode in ThemeMode.values) {
      if (mode.name == name) {
        return mode;
      }
    }
    return ThemeMode.system;
  }
}
