import 'package:flutter/material.dart';

/// Everything the player can change in the Settings screen. It is saved on
/// the phone (not in Firebase), so each device keeps its own choices.
class AppSettings {
  final ThemeMode themeMode;
  final bool soundEffects;

  /// Read each question and its four answers aloud when it appears.
  final bool readAloud;

  /// Speed of the voice, from 0.0 (slowest) to 1.0 (fastest).
  final double speechRate;

  /// Show the microphone button so questions can be answered by voice.
  final bool voiceAnswers;

  final bool notifyChallenges;
  final bool notifyResults;
  final bool dailyReminder;
  final bool streakReminder;

  /// Time of the daily reminder, in minutes after midnight.
  final int reminderMinutes;

  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.soundEffects = true,
    this.readAloud = false,
    this.speechRate = defaultSpeechRate,
    this.voiceAnswers = true,
    this.notifyChallenges = true,
    this.notifyResults = true,
    this.dailyReminder = true,
    this.streakReminder = true,
    this.reminderMinutes = defaultReminderMinutes,
  });

  static const double defaultSpeechRate = 0.5;

  /// 18:00.
  static const int defaultReminderMinutes = 18 * 60;

  TimeOfDay get reminderTime =>
      TimeOfDay(hour: reminderMinutes ~/ 60, minute: reminderMinutes % 60);

  AppSettings copyWith({
    ThemeMode? themeMode,
    bool? soundEffects,
    bool? readAloud,
    double? speechRate,
    bool? voiceAnswers,
    bool? notifyChallenges,
    bool? notifyResults,
    bool? dailyReminder,
    bool? streakReminder,
    int? reminderMinutes,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      soundEffects: soundEffects ?? this.soundEffects,
      readAloud: readAloud ?? this.readAloud,
      speechRate: speechRate ?? this.speechRate,
      voiceAnswers: voiceAnswers ?? this.voiceAnswers,
      notifyChallenges: notifyChallenges ?? this.notifyChallenges,
      notifyResults: notifyResults ?? this.notifyResults,
      dailyReminder: dailyReminder ?? this.dailyReminder,
      streakReminder: streakReminder ?? this.streakReminder,
      reminderMinutes: reminderMinutes ?? this.reminderMinutes,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.themeMode == themeMode &&
      other.soundEffects == soundEffects &&
      other.readAloud == readAloud &&
      other.speechRate == speechRate &&
      other.voiceAnswers == voiceAnswers &&
      other.notifyChallenges == notifyChallenges &&
      other.notifyResults == notifyResults &&
      other.dailyReminder == dailyReminder &&
      other.streakReminder == streakReminder &&
      other.reminderMinutes == reminderMinutes;

  @override
  int get hashCode => Object.hash(
    themeMode,
    soundEffects,
    readAloud,
    speechRate,
    voiceAnswers,
    notifyChallenges,
    notifyResults,
    dailyReminder,
    streakReminder,
    reminderMinutes,
  );
}
