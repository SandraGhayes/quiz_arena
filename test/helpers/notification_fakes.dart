import 'package:quiz_arena/models/app_notification.dart';
import 'package:quiz_arena/services/notification_service.dart';
import 'package:quiz_arena/services/notification_state_store.dart';

/// A notification that was planned for later.
class ScheduledItem {
  final AppNotification notification;
  final DateTime at;

  ScheduledItem(this.notification, this.at);
}

/// Remembers every call, so a test can check what the app asked for.
class FakeNotificationService implements NotificationService {
  final List<AppNotification> shown = [];
  final Map<int, ScheduledItem> scheduled = {};
  final List<int> cancelled = [];
  void Function(String? payload)? onTap;
  int initializations = 0;
  int permissionRequests = 0;

  /// What the phone says about permission.
  bool allowed = true;

  /// What happens when the player is asked.
  bool grantWhenAsked = true;

  /// The notification that started the app.
  String? launched;

  @override
  Future<void> initialize(void Function(String? payload) onTap) async {
    initializations++;
    this.onTap = onTap;
  }

  @override
  Future<String?> launchPayload() async => launched;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    allowed = grantWhenAsked;
    return allowed;
  }

  @override
  Future<bool> isAllowed() async => allowed;

  @override
  Future<void> show(AppNotification notification) async {
    shown.add(notification);
  }

  @override
  Future<void> schedule(AppNotification notification, DateTime at) async {
    scheduled[notification.id] = ScheduledItem(notification, at);
  }

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    scheduled.remove(id);
  }

  /// The player taps a notification while the app is running.
  void tap(String payload) => onTap?.call(payload);
}

/// The notification memory, in memory.
class MemoryNotificationStateStore implements NotificationStateStore {
  final Map<String, Set<String>> handled = {};
  bool asked = false;

  @override
  Future<Set<String>?> loadHandled(String uid) async => handled[uid]?.toSet();

  @override
  Future<void> saveHandled(String uid, Set<String> keys) async {
    handled[uid] = keys.toSet();
  }

  @override
  Future<bool> wasPermissionAsked() async => asked;

  @override
  Future<void> markPermissionAsked() async => asked = true;
}
