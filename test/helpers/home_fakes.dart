import 'package:quiz_arena/models/daily_challenge.dart';
import 'package:quiz_arena/services/daily_challenge_store.dart';
import 'package:quiz_arena/services/play_history_source.dart';

/// A play history that returns the times it was given.
class FakePlayHistory implements PlayHistorySource {
  List<DateTime> times;
  bool fail = false;
  int reads = 0;

  FakePlayHistory([this.times = const []]);

  @override
  Future<List<DateTime>> playTimes(String uid) async {
    reads++;
    if (fail) {
      throw StateError('cannot read the history');
    }
    return times;
  }
}

/// Remembers the done days in memory, per player.
class FakeDailyStore implements DailyChallengeStore {
  final Map<String, String> lastDone = {};
  bool failReading = false;
  bool failWriting = false;

  @override
  Future<bool> isDone(String uid, DailyChallenge challenge) async {
    if (failReading) {
      throw StateError('cannot read');
    }
    return lastDone[uid] == challenge.dayKey;
  }

  @override
  Future<void> markDone(String uid, DailyChallenge challenge) async {
    if (failWriting) {
      throw StateError('cannot write');
    }
    lastDone[uid] = challenge.dayKey;
  }
}
