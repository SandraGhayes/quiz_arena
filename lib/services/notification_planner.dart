import '../models/app_notification.dart';
import '../models/app_settings.dart';
import '../models/challenge.dart';
import '../models/daily_challenge.dart';
import '../models/game_result.dart';
import 'streak_calculator.dart';

/// What to show right now after the challenges changed.
class ChallengePlan {
  final List<AppNotification> toShow;

  /// Every challenge event handled so far, shown or not. Keep it, and give
  /// it back next time, so nothing is announced twice.
  final Set<String> handled;

  const ChallengePlan({required this.toShow, required this.handled});
}

/// A notification for a time in the future.
class PlannedReminder {
  final AppNotification notification;
  final DateTime at;

  const PlannedReminder({required this.notification, required this.at});
}

/// Decides which notifications to show and when. It only works on the
/// values it is given (no phone, no clock of its own), so every rule has a
/// plain unit test.
abstract final class NotificationPlanner {
  static const int dailyReminderId = 1;
  static const int streakReminderId = 2;

  /// Challenge notifications get ids from here up, so they never share an
  /// id with the two reminders.
  static const int _challengeIdBase = 1000;

  /// The streak reminder goes out at 20:00.
  static const int streakReminderHour = 20;

  static String inviteKey(String challengeId) => 'invite:$challengeId';

  static String resultKey(String challengeId) => 'result:$challengeId';

  /// Compares the challenges before and after a change.
  ///
  ///  * [previous]: the list before, or null when this is the first list
  ///    since the app started.
  ///  * [handled]: the events already handled in earlier runs, or null if
  ///    this phone has never seen this player's challenges. Then the
  ///    current list is only remembered, and nothing is shown, so a new
  ///    install does not announce every old challenge.
  static ChallengePlan planChallenges({
    required String uid,
    required List<Challenge>? previous,
    required List<Challenge> current,
    required Set<String>? handled,
    required AppSettings settings,
  }) {
    final bool seeding = handled == null;
    final Set<String> done = {...?handled};
    final List<AppNotification> toShow = [];

    for (Challenge challenge in current) {
      // A friend challenged me and I have not answered yet. A challenge I
      // sent is never announced to me.
      if (challenge.canRespond(uid)) {
        String key = inviteKey(challenge.id);
        if (done.add(key) && !seeding && settings.notifyChallenges) {
          toShow.add(_invite(challenge));
        }
      }

      // A challenge I am in is finished.
      bool mine = challenge.fromUid == uid || challenge.toUid == uid;
      if (challenge.isCompleted && mine) {
        String key = resultKey(challenge.id);
        if (done.add(key) &&
            !seeding &&
            settings.notifyResults &&
            _finishedByTheOther(uid, challenge, previous)) {
          toShow.add(_result(uid, challenge));
        }
      }
    }
    return ChallengePlan(toShow: toShow, handled: done);
  }

  /// False when the player's own score is what finished the challenge: they
  /// are looking at the result already.
  static bool _finishedByTheOther(
    String uid,
    Challenge challenge,
    List<Challenge>? previous,
  ) {
    if (previous == null) {
      return true;
    }
    for (Challenge before in previous) {
      if (before.id == challenge.id) {
        return before.hasSubmitted(uid);
      }
    }
    return true;
  }

  /// A stable number for a key, kept away from the reminder ids.
  static int idFor(String key) => _challengeIdBase + (key.hashCode & 0x3FFFFFF);

  static AppNotification _invite(Challenge challenge) {
    String topic = challenge.category == null ? '' : ' (${challenge.category})';
    return AppNotification(
      id: idFor(inviteKey(challenge.id)),
      title: 'New challenge',
      body: '${challenge.fromNickname} challenged you$topic. Tap to answer.',
      payload: NotificationTarget.challenge(challenge.id).payload,
    );
  }

  static AppNotification _result(String uid, Challenge challenge) {
    String opponent = challenge.opponentNickname(uid);
    String outcome = Challenge.outcomeFor(uid, challenge.winnerUid);
    String body;
    if (outcome == GameResult.win) {
      body = 'You beat $opponent!';
    } else if (outcome == GameResult.loss) {
      body = '$opponent won this time.';
    } else {
      body = "It's a tie with $opponent.";
    }
    return AppNotification(
      id: idFor(resultKey(challenge.id)),
      title: 'Challenge result is ready',
      body: body,
      payload: NotificationTarget.challenge(challenge.id).payload,
    );
  }

  /// The reminders to schedule. Each one is a single notification for the
  /// next time it is useful; the app plans again when a game ends, when
  /// the settings change and when it starts.
  static List<PlannedReminder> planReminders({
    required DateTime now,
    required AppSettings settings,
    required Streak streak,
    required bool dailyDone,
    required String dailyLabel,
  }) {
    final List<PlannedReminder> reminders = [];

    if (settings.dailyReminder) {
      DateTime today = DateTime(
        now.year,
        now.month,
        now.day,
        settings.reminderMinutes ~/ 60,
        settings.reminderMinutes % 60,
      );
      // Not today when it is done already or the time has passed.
      DateTime at = !dailyDone && today.isAfter(now)
          ? today
          : DateTime(
              now.year,
              now.month,
              now.day + 1,
              settings.reminderMinutes ~/ 60,
              settings.reminderMinutes % 60,
            );
      reminders.add(
        PlannedReminder(
          at: at,
          notification: AppNotification(
            id: dailyReminderId,
            title: 'Your daily challenge is waiting',
            body:
                '$dailyLabel, ${DailyChallenge.questionCount} questions. '
                'Keep your streak going.',
            payload: NotificationTarget.daily.payload,
          ),
        ),
      );
    }

    if (settings.streakReminder && streak.current >= 1) {
      DateTime tonight = DateTime(
        now.year,
        now.month,
        now.day,
        streakReminderHour,
      );
      DateTime? at;
      if (streak.playedToday) {
        // Safe today. The streak is in danger tomorrow night, unless a
        // game is played before then and the reminder is planned again.
        at = DateTime(now.year, now.month, now.day + 1, streakReminderHour);
      } else if (tonight.isAfter(now)) {
        at = tonight;
      }
      if (at != null) {
        reminders.add(
          PlannedReminder(
            at: at,
            notification: AppNotification(
              id: streakReminderId,
              title: 'Your streak ends tonight',
              body:
                  'Play one game to keep your ${streak.current}-day streak '
                  'alive.',
              payload: NotificationTarget.streak.payload,
            ),
          ),
        );
      }
    }
    return reminders;
  }
}
