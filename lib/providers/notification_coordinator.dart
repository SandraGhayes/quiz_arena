import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_notification.dart';
import '../models/app_settings.dart';
import '../models/challenge.dart';
import '../services/notification_planner.dart';
import '../services/notification_service.dart';
import '../services/notification_state_store.dart';
import '../services/streak_calculator.dart';
import 'home_provider.dart';
import 'settings_provider.dart';

/// Connects the app to the notification system.
///
///  * Watches the player's challenges and shows a notification for a new
///    challenge or a finished one (while the app is running: without a
///    server there is no way to reach a closed app).
///  * Plans the daily and streak reminders with the phone's alarm, so they
///    appear even when the app is closed.
///  * Sends a tap on a notification to the screen it is about.
class NotificationCoordinator extends ChangeNotifier {
  final NotificationService _service;
  final NotificationStateStore _store;
  final SettingsProvider _settingsProvider;
  final DateTime Function() _clock;

  /// True when the player wants notifications but the phone blocks them.
  bool permissionBlocked = false;

  String? _uid;
  bool _started = false;
  Future<void>? _serviceInit;

  // Challenges.
  Listenable? _challengeSource;
  VoidCallback? _challengeListener;
  List<Challenge>? _previousChallenges;
  Set<String>? _handled;
  bool _handledLoaded = false;

  // Reminders.
  HomeProvider? _home;
  VoidCallback? _homeListener;
  Streak? _streak;
  bool? _dailyDone;
  String? _dailyLabel;

  // Settings.
  AppSettings _lastSettings;

  // Taps.
  void Function(NotificationTarget target)? _open;
  NotificationTarget? _pending;

  /// Work is done one piece at a time, in the order it arrived, so two
  /// changes in a row can't mix up what is saved.
  Future<void> _queue = Future<void>.value();
  bool _disposed = false;

  NotificationCoordinator({
    required this._service,
    required this._store,
    required SettingsProvider settings,
    DateTime Function()? clock,
  }) : _settingsProvider = settings,
       _clock = clock ?? DateTime.now,
       _lastSettings = settings.settings {
    _settingsProvider.addListener(_settingsChanged);
  }

  /// The home numbers the reminders are planned from, once the home screen
  /// has registered with [watchHome].
  HomeProvider? get home => _home;

  AppSettings get _settings => _settingsProvider.settings;

  bool get _wantsNotifications =>
      _settings.notifyChallenges ||
      _settings.notifyResults ||
      _settings.dailyReminder ||
      _settings.streakReminder;

  void _enqueue(Future<void> Function() work) {
    _queue = _queue
        .then((_) async {
          // Nothing is shown before the service has started.
          await _serviceInit;
          await work();
        })
        .catchError((Object error) {
          debugPrint('Notification work failed: $error');
        });
  }

  /// Waits for the work started so far. For tests.
  @visibleForTesting
  Future<void> get idle => _queue;

  /// Starts for a signed-in player. Safe to call again for the same one.
  Future<void> start(String uid) async {
    if (_started && _uid == uid) {
      return;
    }
    _started = true;
    _uid = uid;
    _previousChallenges = null;
    _handled = null;
    _handledLoaded = false;

    await (_serviceInit ??= _startService());
    await _checkPermission(askIfNeverAsked: true);
  }

  Future<void> _startService() async {
    await _service.initialize(handleTap);
    // The notification that started the app, if any: held until the home
    // screen is ready to open its screen.
    NotificationTarget? launched = NotificationTarget.parse(
      await _service.launchPayload(),
    );
    if (launched != null) {
      _deliver(launched);
    }
  }

  /// The player signed out: nothing is planned or shown for them any more.
  Future<void> stop() async {
    unwatchChallenges();
    unwatchHome();
    detachScreen();
    _started = false;
    _uid = null;
    _streak = null;
    _dailyDone = null;
    _dailyLabel = null;
    _pending = null;
    await _service.cancel(NotificationPlanner.dailyReminderId);
    await _service.cancel(NotificationPlanner.streakReminderId);
  }

  // Challenges ------------------------------------------------------------

  /// Looks at [read] every time [source] changes.
  void watchChallenges(Listenable source, List<Challenge>? Function() read) {
    unwatchChallenges();
    void listener() => challengesChanged(read());
    _challengeSource = source;
    _challengeListener = listener;
    source.addListener(listener);
    listener();
  }

  void unwatchChallenges() {
    VoidCallback? listener = _challengeListener;
    if (listener != null) {
      _challengeSource?.removeListener(listener);
    }
    _challengeSource = null;
    _challengeListener = null;
  }

  /// The challenge list changed: show what is new.
  void challengesChanged(List<Challenge>? list) {
    String? uid = _uid;
    if (uid == null || list == null) {
      return;
    }
    _enqueue(() async {
      if (!_handledLoaded) {
        _handled = await _store.loadHandled(uid);
        _handledLoaded = true;
      }
      ChallengePlan plan = NotificationPlanner.planChallenges(
        uid: uid,
        previous: _previousChallenges,
        current: list,
        handled: _handled,
        settings: _settings,
      );
      _previousChallenges = list;
      _handled = plan.handled;
      for (AppNotification notification in plan.toShow) {
        await _service.show(notification);
      }
      await _store.saveHandled(uid, plan.handled);
    });
  }

  // Reminders -------------------------------------------------------------

  /// Plans the reminders again each time the home screen has fresh numbers
  /// (when it opens, after a game, after the daily challenge is done).
  void watchHome(HomeProvider home) {
    unwatchHome();
    void listener() {
      if (home.isLoading || home.daily == null) {
        return;
      }
      Streak newStreak = home.streak;
      bool done = home.dailyDone;
      String label = home.daily!.categoryLabel;
      bool same =
          _streak != null &&
          _streak!.current == newStreak.current &&
          _streak!.playedToday == newStreak.playedToday &&
          _dailyDone == done &&
          _dailyLabel == label;
      _streak = newStreak;
      _dailyDone = done;
      _dailyLabel = label;
      if (!same) {
        reschedule();
      }
    }

    _home = home;
    _homeListener = listener;
    home.addListener(listener);
    listener();
  }

  void unwatchHome() {
    VoidCallback? listener = _homeListener;
    if (listener != null) {
      _home?.removeListener(listener);
    }
    _home = null;
    _homeListener = null;
  }

  /// Cancels both reminders and plans them again from the latest numbers
  /// and settings. Does nothing until the home screen has given numbers.
  void reschedule() {
    Streak? streak = _streak;
    bool? done = _dailyDone;
    String? label = _dailyLabel;
    if (streak == null || done == null || label == null) {
      return;
    }
    _enqueue(() async {
      await _service.cancel(NotificationPlanner.dailyReminderId);
      await _service.cancel(NotificationPlanner.streakReminderId);
      List<PlannedReminder> reminders = NotificationPlanner.planReminders(
        now: _clock(),
        settings: _settings,
        streak: streak,
        dailyDone: done,
        dailyLabel: label,
      );
      for (PlannedReminder reminder in reminders) {
        await _service.schedule(reminder.notification, reminder.at);
      }
    });
  }

  // Settings and permission ----------------------------------------------

  void _settingsChanged() {
    AppSettings before = _lastSettings;
    AppSettings now = _settings;
    _lastSettings = now;

    if (before.dailyReminder != now.dailyReminder ||
        before.streakReminder != now.streakReminder ||
        before.reminderMinutes != now.reminderMinutes) {
      reschedule();
    }
    bool turnedOn =
        (!before.notifyChallenges && now.notifyChallenges) ||
        (!before.notifyResults && now.notifyResults) ||
        (!before.dailyReminder && now.dailyReminder) ||
        (!before.streakReminder && now.streakReminder);
    if (turnedOn && _started) {
      _enqueue(() => _checkPermission(askIfNeverAsked: false, force: true));
    }
  }

  /// Asks for the permission the first time (or when the player turns a
  /// notification on), and remembers whether the phone blocks them.
  Future<void> _checkPermission({
    required bool askIfNeverAsked,
    bool force = false,
  }) async {
    if (!_wantsNotifications) {
      return;
    }
    bool allowed = await _service.isAllowed();
    if (!allowed) {
      bool asked = await _store.wasPermissionAsked();
      if (force || (askIfNeverAsked && !asked)) {
        await _store.markPermissionAsked();
        allowed = await _service.requestPermission();
      }
    }
    if (_disposed) {
      return;
    }
    bool blocked = !allowed;
    if (blocked != permissionBlocked) {
      permissionBlocked = blocked;
      notifyListeners();
    }
  }

  /// Shows a notification at once, so the player can see that they work.
  Future<void> sendTest() async {
    await _checkPermission(askIfNeverAsked: false, force: true);
    await _service.show(
      AppNotification(
        id: 3,
        title: 'Quiz Arena',
        body: 'Notifications are working. Tap to open the app.',
        payload: NotificationTarget.streak.payload,
      ),
    );
  }

  // Taps ------------------------------------------------------------------

  /// A tap on a notification, with the payload it carries.
  void handleTap(String? payload) {
    NotificationTarget? target = NotificationTarget.parse(payload);
    if (target != null) {
      _deliver(target);
    }
  }

  void _deliver(NotificationTarget target) {
    void Function(NotificationTarget)? open = _open;
    if (open == null) {
      // The home screen is not up yet (cold start, or signed out).
      _pending = target;
      return;
    }
    open(target);
  }

  /// The home screen is up and can open screens. A tap that came earlier
  /// is delivered now.
  void attachScreen(void Function(NotificationTarget target) open) {
    _open = open;
    NotificationTarget? pending = _pending;
    if (pending != null) {
      _pending = null;
      open(pending);
    }
  }

  void detachScreen() {
    _open = null;
  }

  @override
  void dispose() {
    _disposed = true;
    _settingsProvider.removeListener(_settingsChanged);
    unwatchChallenges();
    unwatchHome();
    super.dispose();
  }
}
