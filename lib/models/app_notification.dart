/// One notification: what it says and where a tap on it goes.
class AppNotification {
  /// The same id replaces the notification that is already shown or
  /// scheduled with that id.
  final int id;
  final String title;
  final String body;

  /// Says which screen a tap opens. See [NotificationTarget].
  final String? payload;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    this.payload,
  });
}

/// Where a tap on a notification goes.
enum NotificationScreen {
  /// The details of one challenge.
  challenge,

  /// Today's daily challenge.
  daily,

  /// The home screen, where the streak is.
  streak,
}

/// The screen a notification opens. It is kept as text (the payload) inside
/// the notification, and read back when the player taps it.
class NotificationTarget {
  final NotificationScreen screen;

  /// Only for [NotificationScreen.challenge].
  final String? challengeId;

  const NotificationTarget._(this.screen, this.challengeId);

  static const NotificationTarget daily = NotificationTarget._(
    NotificationScreen.daily,
    null,
  );

  static const NotificationTarget streak = NotificationTarget._(
    NotificationScreen.streak,
    null,
  );

  factory NotificationTarget.challenge(String id) =>
      NotificationTarget._(NotificationScreen.challenge, id);

  static const String _challengePrefix = 'challenge:';

  String get payload {
    switch (screen) {
      case NotificationScreen.challenge:
        return '$_challengePrefix$challengeId';
      case NotificationScreen.daily:
        return 'daily';
      case NotificationScreen.streak:
        return 'streak';
    }
  }

  /// Reads a payload. Null for an empty or unknown one, so a notification
  /// from an older version of the app never crashes the app.
  static NotificationTarget? parse(String? payload) {
    if (payload == null) {
      return null;
    }
    if (payload == 'daily') {
      return daily;
    }
    if (payload == 'streak') {
      return streak;
    }
    if (payload.startsWith(_challengePrefix) &&
        payload.length > _challengePrefix.length) {
      return NotificationTarget.challenge(
        payload.substring(_challengePrefix.length),
      );
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is NotificationTarget &&
      other.screen == screen &&
      other.challengeId == challengeId;

  @override
  int get hashCode => Object.hash(screen, challengeId);

  @override
  String toString() => 'NotificationTarget($payload)';
}
