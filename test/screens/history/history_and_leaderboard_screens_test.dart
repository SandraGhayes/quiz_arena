import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/game_result.dart';
import 'package:quiz_arena/models/leaderboard.dart';
import 'package:quiz_arena/models/player_stats.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/screens/history/accuracy_charts.dart';
import 'package:quiz_arena/screens/history/history_screen.dart';
import 'package:quiz_arena/screens/leaderboard/leaderboard_screen.dart';
import 'package:quiz_arena/services/leaderboard_service.dart';
import 'package:quiz_arena/services/result_service.dart';

import '../../helpers/member3_fakes.dart';

GameResult _game(
  String id, {
  String mode = GameResult.solo,
  String? outcome,
  String category = 'Science',
  int correct = 3,
  int total = 5,
  int day = 1,
}) {
  return GameResult(
    id: id,
    mode: mode,
    category: category,
    difficulty: 'easy',
    points: correct * 100,
    correct: correct,
    totalQuestions: total,
    timeMs: 20000,
    bestStreak: correct,
    outcome: outcome,
    opponentNickname: mode == GameResult.challenge ? 'Alice' : null,
    createdAt: DateTime(2026, 12, day, 18, 5),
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

class _FakeLeaderboards extends LeaderboardService {
  Leaderboard global;
  Leaderboard weekly;

  _FakeLeaderboards(this.global, this.weekly)
    : super(db: FakeFirebaseFirestore());

  @override
  Future<Leaderboard> getGlobal(String uid) async => global;

  @override
  Future<Leaderboard> getWeekly(String uid) async => weekly;
}

AuthViewModel _auth({bool guest = false}) {
  return AuthViewModel(
    authStateChanges: Stream<User?>.value(
      FakeUser(uid: 'bob', isAnonymous: guest),
    ),
    userService: FakeUserService()..addUser('bob', 'Bob'),
  );
}

Future<void> _pumpWithAuth(
  WidgetTester tester,
  Widget screen, {
  bool guest = false,
}) async {
  tester.view.physicalSize = const Size(600, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  // In the app these screens only open after login, so let the fake
  // sign-in finish before building them.
  AuthViewModel auth = _auth(guest: guest);
  addTearDown(auth.dispose);
  await tester.pumpWidget(const SizedBox());
  await tester.pump();

  await tester.pumpWidget(
    ChangeNotifierProvider<AuthViewModel>.value(
      value: auth,
      child: MaterialApp(home: screen),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  group('accuracy charts', () {
    Future<void> pumpChart(WidgetTester tester, Widget chart) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: chart)),
        ),
      );
    }

    testWidgets('donut with no games shows 0%', (tester) async {
      await pumpChart(tester, AccuracyDonut(stats: PlayerStats([])));

      expect(find.text('0%'), findsOneWidget);
      expect(find.byType(PieChart), findsOneWidget);
    });

    testWidgets('donut shows the overall accuracy', (tester) async {
      PlayerStats stats = PlayerStats([
        _game('a', correct: 4, total: 5),
        _game('b', correct: 2, total: 5),
      ]);
      await pumpChart(tester, AccuracyDonut(stats: stats));

      expect(find.text('60%'), findsOneWidget);
    });

    testWidgets('the line chart needs at least 2 games', (tester) async {
      await pumpChart(tester, const RecentAccuracyChart(accuracy: [0.5]));

      expect(find.textContaining('Play at least 2 games'), findsOneWidget);
      expect(find.byType(LineChart), findsNothing);
    });

    testWidgets('the line chart draws one point per game', (tester) async {
      await pumpChart(
        tester,
        const RecentAccuracyChart(accuracy: [0.2, 0.6, 1.0]),
      );

      LineChart chart = tester.widget(find.byType(LineChart));
      List<FlSpot> spots = chart.data.lineBarsData.single.spots;
      expect(spots.map((s) => s.y), [20, 60, 100]);
    });

    testWidgets('category bars, best category first', (tester) async {
      PlayerStats stats = PlayerStats([
        _game('a', category: 'Art', correct: 1, total: 5),
        _game('b', category: 'History', correct: 5, total: 5),
      ]);
      await pumpChart(tester, CategoryAccuracyBars(stats: stats));

      expect(find.text('100%'), findsOneWidget);
      expect(find.text('20%'), findsOneWidget);
      double history = tester.getTopLeft(find.text('History')).dy;
      double art = tester.getTopLeft(find.text('Art')).dy;
      expect(history, lessThan(art));
    });
  });

  group('HistoryScreen', () {
    testWidgets('guests are asked to create an account', (tester) async {
      await _pumpWithAuth(tester, const HistoryScreen(), guest: true);

      expect(find.textContaining("Guest games aren't saved"), findsOneWidget);
      expect(find.text('Create an account'), findsOneWidget);
    });

    testWidgets('shows the match history and the stats', (tester) async {
      _FakeResults results = _FakeResults()
        ..results = [
          _game(
            'c1_bob',
            mode: GameResult.challenge,
            outcome: GameResult.win,
            category: 'History',
            correct: 4,
            day: 3,
          ),
          _game('s1_bob', correct: 2, day: 2),
        ];
      await _pumpWithAuth(tester, HistoryScreen(service: results));

      expect(find.text('Challenge vs Alice'), findsOneWidget);
      expect(find.textContaining('Won · 4/5 correct'), findsOneWidget);
      expect(find.textContaining('3/12/2026 18:05'), findsOneWidget);
      expect(find.text('Solo game'), findsOneWidget);
      expect(find.text('400 pts'), findsOneWidget);

      await tester.tap(find.text('Stats'));
      await tester.pumpAndSettle();

      expect(find.text('60%'), findsOneWidget); // 6 of 10 correct
      expect(find.text('6 of 10 correct'), findsOneWidget);
      expect(
        find.widgetWithText(ListTile, 'Games played'),
        findsOneWidget,
      );
      expect(find.byType(LineChart), findsOneWidget);
      expect(find.text('By category'), findsOneWidget);
    });

    testWidgets('no games yet', (tester) async {
      await _pumpWithAuth(tester, HistoryScreen(service: _FakeResults()));

      expect(find.text('No games played yet.'), findsOneWidget);
    });

    testWidgets('offline with nothing on the phone shows Try again',
        (tester) async {
      _FakeResults results = _FakeResults()..offline = true;
      await _pumpWithAuth(tester, HistoryScreen(service: results));

      expect(find.text('Could not load your games.'), findsOneWidget);

      results.offline = false;
      results.results = [_game('s1_bob')];
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Solo game'), findsOneWidget);
    });
  });

  group('LeaderboardScreen', () {
    _FakeLeaderboards boards() {
      return _FakeLeaderboards(
        Leaderboard(
          entries: [
            LeaderboardEntry(uid: 'a', nickname: 'Ann', points: 900),
            LeaderboardEntry(uid: 'bob', nickname: 'Bob', points: 700),
            LeaderboardEntry(uid: 'c', nickname: 'Cy', points: 700),
            LeaderboardEntry(uid: 'd', nickname: 'Di', points: 100),
          ],
          myPoints: 700,
          myRank: 2,
        ),
        Leaderboard(entries: [], myPoints: 0, myRank: null),
      );
    }

    testWidgets('all time: my rank, shared ranks and "(you)"',
        (tester) async {
      await _pumpWithAuth(tester, LeaderboardScreen(service: boards()));

      expect(find.text('Your rank: #2'), findsOneWidget);
      expect(find.text('Bob (you)'), findsOneWidget);
      expect(find.text('Ann'), findsOneWidget);
      List<String> ranks = tester
          .widgetList<CircleAvatar>(find.byType(CircleAvatar))
          .map((avatar) => (avatar.child as Text).data!)
          .toList();
      expect(ranks, ['1', '2', '2', '4']);
    });

    testWidgets('this week: empty board and no rank yet', (tester) async {
      await _pumpWithAuth(tester, LeaderboardScreen(service: boards()));

      await tester.tap(find.text('This week'));
      await tester.pumpAndSettle();

      expect(find.text('No games yet this week'), findsOneWidget);
      expect(find.textContaining('No scores yet'), findsOneWidget);
      expect(
        find.text('Best game in week ${LeaderboardService.currentWeekKey()}'),
        findsOneWidget,
      );
    });

    testWidgets("guests see the board but aren't ranked", (tester) async {
      await _pumpWithAuth(
        tester,
        LeaderboardScreen(service: boards()),
        guest: true,
      );

      expect(find.text("Guests aren't ranked"), findsOneWidget);
      expect(find.text('Your rank: #2'), findsNothing);
      expect(find.text('Ann'), findsOneWidget);
    });
  });
}
