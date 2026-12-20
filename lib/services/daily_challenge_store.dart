import 'package:shared_preferences/shared_preferences.dart';

import '../models/daily_challenge.dart';

/// Remembers which day's daily challenge a player has finished, so the home
/// screen can show it as done and the reminder can be skipped.
abstract class DailyChallengeStore {
  Future<bool> isDone(String uid, DailyChallenge challenge);

  Future<void> markDone(String uid, DailyChallenge challenge);
}

/// Keeps one value per player: the day key of the last finished challenge.
class PreferencesDailyChallengeStore implements DailyChallengeStore {
  SharedPreferencesAsync? _prefs;

  PreferencesDailyChallengeStore([this._prefs]);

  // Created on first use, so building the store never touches storage.
  SharedPreferencesAsync get _storage => _prefs ??= SharedPreferencesAsync();

  static String keyFor(String uid) => 'daily.lastDone.$uid';

  @override
  Future<bool> isDone(String uid, DailyChallenge challenge) async {
    return await _storage.getString(keyFor(uid)) == challenge.dayKey;
  }

  @override
  Future<void> markDone(String uid, DailyChallenge challenge) {
    return _storage.setString(keyFor(uid), challenge.dayKey);
  }
}
