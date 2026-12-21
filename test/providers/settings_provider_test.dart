import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/app_settings.dart';
import 'package:quiz_arena/providers/settings_provider.dart';

import '../helpers/memory_settings_store.dart';

void main() {
  group('SettingsProvider', () {
    test('starts in the saved theme mode', () async {
      final store = MemorySettingsStore(
        const AppSettings(themeMode: ThemeMode.dark),
      );

      final provider = await SettingsProvider.load(store);

      expect(provider.themeMode, ThemeMode.dark);
    });

    test('a store that cannot be read gives the default settings', () async {
      final store = MemorySettingsStore()..failLoading = true;

      final provider = await SettingsProvider.load(store);

      expect(provider.settings, const AppSettings());
    });

    test('changing the theme notifies listeners once and saves it', () async {
      final store = MemorySettingsStore();
      final provider = SettingsProvider(store: store);
      int calls = 0;
      provider.addListener(() => calls++);

      await provider.setThemeMode(ThemeMode.dark);

      expect(provider.themeMode, ThemeMode.dark);
      expect(calls, 1);
      expect(store.saved.themeMode, ThemeMode.dark);
    });

    test('setting the same value does not save or notify', () async {
      final store = MemorySettingsStore();
      final provider = SettingsProvider(store: store);
      int calls = 0;
      provider.addListener(() => calls++);

      await provider.setThemeMode(ThemeMode.system);

      expect(calls, 0);
      expect(store.saveCount, 0);
    });

    test('a failed save keeps the change for this run and flags it', () async {
      final store = MemorySettingsStore()..failSaving = true;
      final provider = SettingsProvider(store: store);

      await provider.setReadAloud(true);

      expect(provider.settings.readAloud, isTrue);
      expect(provider.saveFailed, isTrue);
    });

    test('a later successful save clears the failure flag', () async {
      final store = MemorySettingsStore()..failSaving = true;
      final provider = SettingsProvider(store: store);
      await provider.setReadAloud(true);

      store.failSaving = false;
      await provider.setSoundEffects(false);

      expect(provider.saveFailed, isFalse);
    });

    test('speech rate is kept between 0 and 1', () async {
      final provider = SettingsProvider(store: MemorySettingsStore());

      await provider.setSpeechRate(3);
      expect(provider.settings.speechRate, 1.0);

      await provider.setSpeechRate(-1);
      expect(provider.settings.speechRate, 0.0);
    });

    test('the reminder time is stored as minutes after midnight', () async {
      final store = MemorySettingsStore();
      final provider = SettingsProvider(store: store);

      await provider.setReminderTime(const TimeOfDay(hour: 20, minute: 15));

      expect(store.saved.reminderMinutes, 20 * 60 + 15);
    });
  });
}
