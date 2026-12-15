import 'package:dio/dio.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/challenge.dart';
import 'package:quiz_arena/models/trivia_category.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/providers/challenges_provider.dart';
import 'package:quiz_arena/screens/challenges/challenges_screen.dart';
import 'package:quiz_arena/screens/history/history_screen.dart';
import 'package:quiz_arena/screens/leaderboard/leaderboard_screen.dart';
import 'package:quiz_arena/services/api_question_source.dart';
import 'package:quiz_arena/services/challenge_service.dart';
import 'package:quiz_arena/services/leaderboard_service.dart';
import 'package:quiz_arena/services/result_service.dart';
import 'package:quiz_arena/services/trivia_api.dart';

import '../test/helpers/member3_fakes.dart';

// A whole friend challenge between two accounts, through the real screens
// and the real ChallengeService / LeaderboardService / ResultService.
// Firestore is replaced by fake_cloud_firestore (it supports transactions),
// so no internet or Firebase project is needed:
//
//   Alice sends a challenge to Bob -> Alice plays -> Bob accepts and plays
//   the same questions -> both see the winner -> the leaderboards and the
//   match history are updated, and a retried upload doesn't count twice.
//
// Run on a device: flutter test integration_test/friend_challenge_test.dart

class _FakeCategories extends ApiQuestionSource {
  _FakeCategories() : super(TriviaApi(Dio()));

  @override
  Future<List<TriviaCategory>> getCategories() async => const [
    TriviaCategory(id: 17, name: 'Science & Nature'),
  ];
}

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  for (int i = 0; i < 100; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) {
      return;
    }
  }
  fail('Timed out waiting for $finder');
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).first);
  await tester.pump();
  await tester.tap(find.text(text).first);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseFirestore db;
  late FakeUserService users;
  late FakeQuestionSource questions;

  setUp(() async {
    db = FakeFirebaseFirestore();
    users = FakeUserService()
      ..addUser('alice', 'Alice')
      ..addUser('bob', 'Bob');
    questions = FakeQuestionSource();
    Map<String, (String, int)> profiles = {
      'alice': ('Alice', 0),
      'bob': ('Bob', 0),
      'carl': ('Carl', 200),
    };
    for (MapEntry<String, (String, int)> profile in profiles.entries) {
      await db.collection('users').doc(profile.key).set({
        'nickname': profile.value.$1,
        'nicknameLower': profile.value.$1.toLowerCase(),
        'totalPoints': profile.value.$2,
      });
    }
  });

  /// Logs [uid] in and opens [screen], like the app does after login.
  Future<void> openAs(
    WidgetTester tester,
    String uid,
    Widget screen,
  ) async {
    AuthViewModel auth = AuthViewModel(
      authStateChanges: Stream<User?>.value(FakeUser(uid: uid)),
      userService: users,
    );
    addTearDown(auth.dispose);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    await tester.pumpWidget(
      MultiProvider(
        key: ValueKey('$uid-${screen.runtimeType}'),
        providers: [
          Provider<ApiQuestionSource>.value(value: _FakeCategories()),
          ChangeNotifierProvider<AuthViewModel>.value(value: auth),
          ChangeNotifierProvider<ChallengesProvider>(
            create: (context) => ChallengesProvider(
              uid: uid,
              questionSource: questions,
              challengeService: ChallengeService(db: db),
              userService: users,
            ),
          ),
        ],
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Presses Start and answers every question.
  Future<void> playChallenge(WidgetTester tester, List<bool> correct) async {
    await _tap(tester, 'Play now');
    await _waitFor(tester, find.text('Start'));
    await _tap(tester, 'Start');
    for (int i = 1; i <= correct.length; i++) {
      await _waitFor(tester, find.text('Question $i of ${correct.length}'));
      await _tap(tester, correct[i - 1] ? rightAnswer(i) : wrongAnswer(i));
    }
    await _waitFor(tester, find.text('See result'));
  }

  testWidgets('two friends play the same challenge and see the winner',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // 1. Alice sends a challenge to Bob.
    await openAs(tester, 'alice', const ChallengesScreen());
    await _tap(tester, 'New challenge');
    await _waitFor(tester, find.text('Send challenge'));
    await tester.enterText(
      find.widgetWithText(TextFormField, "Friend's nickname"),
      'bob',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Questions (5-50)'),
      '5',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await _tap(tester, 'Send challenge');
    await _waitFor(tester, find.text('You vs Bob'));
    expect(questions.lastAmount, 5);

    // The questions are stored in the challenge, once.
    var stored = await db.collection('challenges').get();
    expect(stored.docs, hasLength(1));
    String challengeId = stored.docs.single.id;
    expect(stored.docs.single.data()['questions'], hasLength(5));

    // 2. Alice plays first: 2 of 5 right.
    await playChallenge(tester, [true, true, false, false, false]);
    await _tap(tester, 'See result');
    await _waitFor(tester, find.textContaining('Waiting for Bob'));

    // 3. Bob sees the challenge he received, accepts and plays.
    await openAs(tester, 'bob', const ChallengesScreen());
    expect(find.text('vs Alice'), findsOneWidget);
    expect(find.text('Received · New challenge from Alice'), findsOneWidget);
    await _tap(tester, 'vs Alice');
    await _waitFor(tester, find.text('Accept'));
    await _tap(tester, 'Accept');
    await _waitFor(tester, find.text('Play now'));
    await playChallenge(tester, [true, true, true, true, false]);
    await _tap(tester, 'See result');

    // 4. Both see the winner.
    await _waitFor(tester, find.text('You win!'));
    Challenge challenge = Challenge.fromDoc(
      await db.collection('challenges').doc(challengeId).get(),
    );
    expect(challenge.status, Challenge.completed);
    expect(challenge.winnerUid, 'bob');
    // Same questions for both players.
    expect(challenge.scores['alice']!.correct, 2);
    expect(challenge.scores['bob']!.correct, 4);

    await openAs(tester, 'alice', const ChallengesScreen());
    await _tap(tester, 'Finished');
    await tester.pumpAndSettle();
    expect(find.text('Sent by you · You lost'), findsOneWidget);
    await _tap(tester, 'vs Bob');
    await _waitFor(tester, find.text('Bob wins!'));

    // 5. The points went on the leaderboards exactly once, even if the
    // upload is retried.
    int bobPoints = challenge.scores['bob']!.points;
    int alicePoints = challenge.scores['alice']!.points;
    ChallengeService service = ChallengeService(db: db);
    await service.submitScore(
      challengeId: challengeId,
      uid: 'bob',
      points: bobPoints,
      correct: 4,
      timeMs: 1000,
      bestStreak: 4,
    );
    var bob = await db.collection('users').doc('bob').get();
    expect(bob.data()!['totalPoints'], bobPoints);

    await openAs(
      tester,
      'bob',
      LeaderboardScreen(service: LeaderboardService(db: db)),
    );
    expect(find.text('Bob (you)'), findsOneWidget);
    expect(find.text('$bobPoints pts'), findsWidgets);
    expect(find.text('Your rank: #1'), findsOneWidget);
    await _tap(tester, 'This week');
    await tester.pumpAndSettle();
    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('$alicePoints pts'), findsOneWidget);

    // 6. Match history and stats.
    await openAs(tester, 'alice', HistoryScreen(service: ResultService(db: db)));
    expect(find.text('Challenge vs Bob'), findsOneWidget);
    expect(find.textContaining('Lost · 2/5 correct'), findsOneWidget);
    await _tap(tester, 'Stats');
    await tester.pumpAndSettle();
    expect(find.text('40%'), findsWidgets);
    expect(find.text('2 of 5 correct'), findsOneWidget);
  });

  testWidgets('a declined challenge shows "Declined by opponent"',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    ChallengeService service = ChallengeService(db: db);
    String id = await service.createChallenge(
      from: users.users['alice']!,
      to: users.users['bob']!,
      category: null,
      difficulty: null,
      questions: makeQuestions(5),
    );
    await service.submitScore(
      challengeId: id,
      uid: 'alice',
      points: 300,
      correct: 3,
      timeMs: 20000,
      bestStreak: 2,
    );

    await openAs(tester, 'bob', const ChallengesScreen());
    await _tap(tester, 'vs Alice');
    await _waitFor(tester, find.text('Decline'));
    await _tap(tester, 'Decline');
    await tester.pumpAndSettle();

    await openAs(tester, 'alice', HistoryScreen(service: ResultService(db: db)));
    expect(find.textContaining('Declined by opponent'), findsOneWidget);
    var alice = await db.collection('users').doc('alice').get();
    expect(alice.data()!['totalPoints'], 0);
  });
}
