import 'package:shared_preferences/shared_preferences.dart';

/// What the notification system remembers between runs of the app.
abstract class NotificationStateStore {
  /// The challenge events already handled for this player. Null when this
  /// phone has never looked at the player's challenges.
  Future<Set<String>?> loadHandled(String uid);

  Future<void> saveHandled(String uid, Set<String> keys);

  /// True once the app has asked for the notification permission.
  Future<bool> wasPermissionAsked();

  Future<void> markPermissionAsked();
}

/// Keeps it in SharedPreferences (SharedPreferencesAsync, as in Lec5).
class PreferencesNotificationStateStore implements NotificationStateStore {
  SharedPreferencesAsync? _prefs;

  PreferencesNotificationStateStore([this._prefs]);

  // Created on first use, so building the store never touches storage.
  SharedPreferencesAsync get _storage => _prefs ??= SharedPreferencesAsync();

  static String handledKey(String uid) => 'notifications.handled.$uid';

  static const String askedKey = 'notifications.permissionAsked';

  @override
  Future<Set<String>?> loadHandled(String uid) async {
    List<String>? saved = await _storage.getStringList(handledKey(uid));
    return saved?.toSet();
  }

  @override
  Future<void> saveHandled(String uid, Set<String> keys) {
    return _storage.setStringList(handledKey(uid), keys.toList());
  }

  @override
  Future<bool> wasPermissionAsked() async {
    return await _storage.getBool(askedKey) ?? false;
  }

  @override
  Future<void> markPermissionAsked() => _storage.setBool(askedKey, true);
}
