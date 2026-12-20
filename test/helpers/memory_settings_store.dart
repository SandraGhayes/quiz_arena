import 'package:quiz_arena/models/app_settings.dart';
import 'package:quiz_arena/services/settings_store.dart';

/// A SettingsStore that keeps the settings in memory, so tests don't need
/// the phone's storage. Set [failSaving] or [failLoading] to test errors.
class MemorySettingsStore implements SettingsStore {
  AppSettings saved;
  bool failSaving = false;
  bool failLoading = false;
  int saveCount = 0;

  MemorySettingsStore([this.saved = const AppSettings()]);

  @override
  Future<AppSettings> load() async {
    if (failLoading) {
      throw StateError('cannot read');
    }
    return saved;
  }

  @override
  Future<void> save(AppSettings settings) async {
    if (failSaving) {
      throw StateError('cannot write');
    }
    saveCount++;
    saved = settings;
  }
}
