import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../models/app_notification.dart';

/// Shows notifications on the phone, now or at a time in the future.
abstract class NotificationService {
  /// Gets the service ready. [onTap] is called with the payload when the
  /// player taps a notification while the app is running.
  Future<void> initialize(void Function(String? payload) onTap);

  /// The payload of the notification that started the app, if the player
  /// opened the app by tapping one.
  Future<String?> launchPayload();

  /// Asks the player to allow notifications (Android 13 and later shows a
  /// question). True when they are allowed.
  Future<bool> requestPermission();

  /// True when notifications are allowed now.
  Future<bool> isAllowed();

  Future<void> show(AppNotification notification);

  /// Shows [notification] at [at], even when the app is closed.
  Future<void> schedule(AppNotification notification, DateTime at);

  Future<void> cancel(int id);
}

/// The flutter_local_notifications package.
///
/// Scheduled times are handed over as exact moments in UTC. That way the
/// plugin never needs to know the phone's time zone name, and the
/// notification still appears at the right local time.
class LocalNotificationService implements NotificationService {
  static const String _channelId = 'quiz_arena_main';
  static const String _channelName = 'Quiz Arena';
  static const String _channelDescription = 'Challenges, results and reminders';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> initialize(void Function(String? payload) onTap) async {
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: (response) => onTap(response.payload),
      );
      _ready = true;
    } catch (error) {
      // For example on a platform without notifications. The app works
      // without them.
      debugPrint('Could not start notifications: $error');
    }
  }

  @override
  Future<String?> launchPayload() async {
    if (!_ready) {
      return null;
    }
    try {
      NotificationAppLaunchDetails? details = await _plugin
          .getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp == true) {
        return details?.notificationResponse?.payload;
      }
    } catch (error) {
      debugPrint('Could not read the launch notification: $error');
    }
    return null;
  }

  @override
  Future<bool> requestPermission() async {
    if (!_ready) {
      return false;
    }
    try {
      // On Android 12 and older there is no question, and this is null.
      return await _android?.requestNotificationsPermission() ?? true;
    } catch (error) {
      debugPrint('Could not ask for notification permission: $error');
      return false;
    }
  }

  @override
  Future<bool> isAllowed() async {
    if (!_ready) {
      return false;
    }
    try {
      return await _android?.areNotificationsEnabled() ?? true;
    } catch (error) {
      debugPrint('Could not check notification permission: $error');
      return false;
    }
  }

  @override
  Future<void> show(AppNotification notification) async {
    if (!_ready) {
      return;
    }
    try {
      await _plugin.show(
        id: notification.id,
        title: notification.title,
        body: notification.body,
        notificationDetails: _details,
        payload: notification.payload,
      );
    } catch (error) {
      debugPrint('Could not show a notification: $error');
    }
  }

  @override
  Future<void> schedule(AppNotification notification, DateTime at) async {
    if (!_ready) {
      return;
    }
    try {
      await _plugin.zonedSchedule(
        id: notification.id,
        title: notification.title,
        body: notification.body,
        scheduledDate: tz.TZDateTime.from(at, tz.UTC),
        notificationDetails: _details,
        // Not to the exact minute, but needs no special permission.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: notification.payload,
      );
    } catch (error) {
      debugPrint('Could not schedule a notification: $error');
    }
  }

  @override
  Future<void> cancel(int id) async {
    if (!_ready) {
      return;
    }
    try {
      await _plugin.cancel(id: id);
    } catch (error) {
      debugPrint('Could not cancel a notification: $error');
    }
  }
}
