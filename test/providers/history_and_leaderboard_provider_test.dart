import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/game_result.dart';
import 'package:quiz_arena/models/leaderboard.dart';
import 'package:quiz_arena/providers/history_provider.dart';
import 'package:quiz_arena/providers/leaderboard_provider.dart';
import 'package:quiz_arena/services/leaderboard_service.dart';
import 'package:quiz_arena/services/local_match_history.dart';
import 'package:quiz_arena/services/result_service.dart';

GameResult _game(
  String id,
  DateTime? date, {
  bool waiting = false,
  String mode = GameResult.solo,
  String? outcome,
  int correct = 3,
}) {
  return GameResult(
    id: id,
    mode: mode,
    category: 'Science',
    difficulty: 'easy',
    points: 300,
    correct: correct,
    totalQuestions: 5,
    timeMs: 20000,
    bestStreak: 2,
    outcome: outcome,
    opponentNickname: null,
    createdAt: date,
    waitingToUpload: waiting,
  );
}

class _FakeResults extends ResultService {
  List<GameResult> results = [];
  bool offline = false;

  _FakeResults() : super(db: FakeFirebaseFirestore());

  @override
  Future<List<GameResult>> getMyResults(String uid) async {
    if (offline) {
      throw Exception('unavailable');
    }
    return results;
  }
}

class _FakeLocal extends LocalMatchHistory {
  List<GameResult> all = [];
  bool? lastOnlyWaiting;

  _FakeLocal() : super(() => throw UnimplementedError());

  @override
  Future<List<GameResult>> matches(
    String uid, {
    bool onlyWaiting = false,
  }) async {
    lastOnlyWaiting = onlyWaiting;
    return onlyWaiting ? all.where((g) => g.waitingToUpload).toList() : all;
  }
}

class _FakeLeaderboards extends LeaderboardService {
  bool fail = false;
  int loads = 0;

  _FakeLeaderboards() : super(db: FakeFirebaseFirestore());

  @override
  Future<Leaderboard> getGlobal(String uid) async {
    loads++;
    if (fail) {
      throw Exception('unavailable');
    }
    return Leaderboard(
      entries: [LeaderboardEntry(uid: uid, nickname: 'Me', points: 900)],
      myPoints: 900,
      myRank: 1,
    );
  }

  @override
  Future<Leaderboard> getWeekly(String uid) async {
    return Leaderboard(entries: [], myPoints: 0, myRank: null);
  }
}

Future<void> _settle() async {
  for (int i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  group('HistoryProvider', () {
    late _FakeResults online;
    late _FakeLocal local;

    setUp(() {
      online = _FakeResults();
      local = _FakeLocal();
    });

    test('online: Firestore history plus games not uploaded yet', () async {
      online.results = [
        _game('s1_bob', DateTime(2026, 12, 3)),
        _game(
          'c1_bob',
          DateTime(2026, 12, 1),
          mode: GameResult.challenge,
          outcome: GameResult.win,
        ),
      ];
      local.all = [
        _game('s1_bob', DateTime(2026, 12, 3)),
        _game('s9_bob', DateTime(2026, 12, 5), waiting: true),
      ];

      HistoryProvider provider = HistoryProvider(
        'bob',
        service: online,
        local: local,
      );
      expect(provider.results, isNull);
      await _settle();

      expect(local.lastOnlyWaiting, isTrue);
      expect(provider.isOffline, isFalse);
      expect(provider.hasError, isFalse);
      expect(provider.results!.map((g) => g.id), ['s9_bob', 's1_bob', 'c1_bob']);
      expect(provider.stats!.gamesPlayed, 3);
      expect(provider.stats!.wins, 1);
    });

    test('offline: shows every game saved on this phone', () async {
      online.offline = true;
      local.all = [
        _game('s1_bob', DateTime(2026, 12, 3)),
        _game('s2_bob', DateTime(2026, 12, 4), waiting: true),
      ];

      HistoryProvider provider = HistoryProvider(
        'bob',
        service: online,
        local: local,
      );
      await _settle();

      expect(provider.isOffline, isTrue);
      expect(local.lastOnlyWaiting, isFalse);
      expect(provider.results!.map((g) => g.id), ['s2_bob', 's1_bob']);
    });

    test('offline with nothing on the phone shows the error', () async {
      online.offline = true;

      HistoryProvider provider = HistoryProvider(
        'bob',
        service: online,
        local: local,
      );
      await _settle();

      expect(provider.hasError, isTrue);
      expect(provider.results, isNull);

      // Try again once the connection is back.
      online.offline = false;
      online.results = [_game('s1_bob', DateTime(2026, 12, 3))];
      await provider.load();
      expect(provider.hasError, isFalse);
      expect(provider.results, hasLength(1));
    });

    test('works without a local database', () async {
      online.results = [_game('s1_bob', DateTime(2026, 12, 3))];

      HistoryProvider provider = HistoryProvider('bob', service: online);
      await _settle();

      expect(provider.results, hasLength(1));
    });

    test('merge: one copy per game, newest first, undated games on top', () {
      List<GameResult> merged = HistoryProvider.merge(
        [
          _game('a', DateTime(2026, 12, 1)),
          _game('b', null),
        ],
        [
          _game('a', DateTime(2026, 12, 1), waiting: true),
          _game('c', DateTime(2026, 12, 9), waiting: true),
        ],
      );

      expect(merged.map((g) => g.id), ['b', 'c', 'a']);
      expect(merged.last.waitingToUpload, isFalse);
    });
  });

  group('LeaderboardProvider', () {
    test('loads both the all-time and the weekly board', () async {
      _FakeLeaderboards service = _FakeLeaderboards();

      LeaderboardProvider provider = LeaderboardProvider('me', service: service);
      expect(provider.isLoading, isTrue);
      await _settle();

      expect(provider.isLoading, isFalse);
      expect(provider.hasError, isFalse);
      expect(provider.global!.myRank, 1);
      expect(provider.weekly!.myRank, isNull);
      expect(provider.weekKey, LeaderboardService.currentWeekKey());
    });

    test('shows the error and can try again', () async {
      _FakeLeaderboards service = _FakeLeaderboards()..fail = true;

      LeaderboardProvider provider = LeaderboardProvider('me', service: service);
      await _settle();
      expect(provider.hasError, isTrue);

      service.fail = false;
      await provider.load();
      expect(provider.hasError, isFalse);
      expect(provider.global, isNotNull);
      expect(service.loads, 2);
    });
  });
}
