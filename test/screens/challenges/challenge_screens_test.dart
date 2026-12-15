import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/challenge.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/providers/challenge_game.dart';
import 'package:quiz_arena/providers/challenges_provider.dart';
import 'package:quiz_arena/screens/challenges/challenge_play_screen.dart';
import 'package:quiz_arena/screens/challenges/challenges_screen.dart';
import 'package:quiz_arena/services/challenge_service.dart';

import '../../helpers/member3_fakes.dart';

AuthViewModel _auth(String uid, {bool guest = false}) {
  FakeUserService users = FakeUserService()..addUser(uid, 'Me');
  return AuthViewModel(
    authStateChanges: Stream<User?>.value(
      FakeUser(uid: uid, isAnonymous: guest),
    ),
    userService: users,
  );
}

void main() {
  group('ChallengesScreen', () {
    late FakeChallengeService service;
    late ChallengesProvider provider;

    setUp(() {
      service = FakeChallengeService();
    });

    Future<void> pumpScreen(WidgetTester tester, {bool guest = false}) async {
      provider = ChallengesProvider(
        uid: 'bob',
        questionSource: FakeQuestionSource(),
        challengeService: service,
        userService: FakeUserService(),
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthViewModel>(
              create: (context) => _auth('bob', guest: guest),
            ),
            ChangeNotifierProvider<ChallengesProvider>.value(value: provider),
          ],
          child: const MaterialApp(home: ChallengesScreen()),
        ),
      );
      await tester.pump();
    }

    tearDown(() {
      provider.dispose();
    });

    testWidgets('guests are asked to create an account', (tester) async {
      await pumpScreen(tester, guest: true);

      expect(find.textContaining('guests'), findsOneWidget);
      expect(find.text('Create an account'), findsOneWidget);
      expect(find.text('Your turn'), findsNothing);
    });

    testWidgets('shows a spinner, then the three tabs', (tester) async {
      await pumpScreen(tester);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      service.challenges.add([
        makeChallenge(id: 'new'),
        makeChallenge(id: 'done', status: Challenge.completed, winnerUid: 'bob'),
      ]);
      await tester.pumpAndSettle();

      expect(find.text('Your turn'), findsOneWidget);
      expect(find.text('Waiting'), findsOneWidget);
      expect(find.text('Finished'), findsOneWidget);
      expect(find.text('vs Alice'), findsOneWidget);
      expect(find.text('Received · New challenge from Alice'), findsOneWidget);

      await tester.tap(find.text('Finished'));
      await tester.pumpAndSettle();
      expect(find.text('Received · You won'), findsOneWidget);

      await tester.tap(find.text('Waiting'));
      await tester.pumpAndSettle();
      expect(find.text('No challenges waiting on friends.'), findsOneWidget);
    });

    testWidgets('the Sent filter hides received challenges', (tester) async {
      await pumpScreen(tester);
      service.challenges.add([makeChallenge(id: 'new')]);
      await tester.pumpAndSettle();
      expect(find.text('vs Alice'), findsOneWidget);

      await tester.tap(find.text('Sent'));
      await tester.pumpAndSettle();

      expect(find.text('vs Alice'), findsNothing);
      expect(find.text('Nothing to play right now.'), findsOneWidget);

      await tester.tap(find.text('Received'));
      await tester.pumpAndSettle();
      expect(find.text('vs Alice'), findsOneWidget);
    });

    testWidgets('a loading error is shown', (tester) async {
      await pumpScreen(tester);

      service.challenges.addError(Exception('permission denied'));
      await tester.pump();

      expect(find.text('Could not load challenges.'), findsOneWidget);
    });
  });

  group('ChallengePlayScreen', () {
    late FakeChallengeService service;
    late MemoryAttemptStore store;
    late ChallengeGame game;

    setUp(() {
      service = FakeChallengeService();
      store = MemoryAttemptStore();
    });

    Future<void> pumpGame(WidgetTester tester) async {
      tester.view.physicalSize = const Size(500, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      game = ChallengeGame(
        challenge: makeChallenge(status: Challenge.accepted, questionCount: 2),
        uid: 'bob',
        nickname: 'Bob',
        challengeService: service,
        attemptStore: store,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider<ChallengeGame>.value(
            value: game,
            child: const ChallengePlayScreen(),
          ),
        ),
      );
    }

    Future<void> playBothQuestions(WidgetTester tester) async {
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.tap(find.text('right 1'));
      await tester.pump(ChallengeGame.feedbackTime);
      await tester.tap(find.text('wrong 2 a'));
      await tester.pump(ChallengeGame.feedbackTime);
      await tester.pump();
    }

    testWidgets('explains the one-try rule before starting', (tester) async {
      await pumpGame(tester);

      expect(find.text('vs Alice'), findsOneWidget);
      expect(find.text('2 questions, 20 seconds each'), findsOneWidget);
      expect(find.textContaining('You only get one try'), findsOneWidget);
    });

    testWidgets('play, then see the score and each answer with the right one',
        (tester) async {
      await pumpGame(tester);

      await playBothQuestions(tester);

      expect(game.phase, ChallengePhase.submitted);
      expect(find.text('${game.player.score} points'), findsOneWidget);
      expect(find.textContaining('1 of 2 correct'), findsOneWidget);
      expect(find.text('You: wrong 2 a\nCorrect: right 2'), findsOneWidget);
      expect(find.text('See result'), findsOneWidget);
      expect(service.submitted.single.correct, 1);
    });

    testWidgets('offline: the score is saved and can be sent later',
        (tester) async {
      service.submitError = Exception('offline');
      await pumpGame(tester);

      await playBothQuestions(tester);

      expect(find.textContaining('No connection right now'), findsOneWidget);
      expect(store.waiting, hasLength(1));

      service.submitError = null;
      await tester.tap(find.text('Try again now'));
      await tester.pump();

      expect(find.text('See result'), findsOneWidget);
      expect(store.waiting, isEmpty);
    });

    testWidgets('shows "Sending your score..." while uploading',
        (tester) async {
      service.submitGate = Completer<void>();
      await pumpGame(tester);

      await playBothQuestions(tester);
      expect(find.text('Sending your score...'), findsOneWidget);

      service.submitGate!.complete();
      await tester.pump();
      expect(find.text('See result'), findsOneWidget);
    });

    testWidgets('a declined challenge shows the error', (tester) async {
      service.submitError = ChallengeException('This challenge was declined.');
      await pumpGame(tester);

      await playBothQuestions(tester);

      expect(find.text('This challenge was declined.'), findsOneWidget);
      expect(find.text('Back'), findsOneWidget);
    });

    testWidgets('back during the game asks, then sends the score so far',
        (tester) async {
      await pumpGame(tester);
      await tester.tap(find.text('Start'));
      await tester.pump();

      // The system back button.
      NavigatorState navigator = tester.state(find.byType(Navigator));
      await navigator.maybePop();
      await tester.pump();
      expect(find.text('Quit challenge?'), findsOneWidget);

      await tester.tap(find.text('Quit'));
      await tester.pump();
      await tester.pump();

      expect(game.phase, ChallengePhase.submitted);
      expect(service.submitted.single.correct, 0);
      expect(game.player.answers, hasLength(2));
    });
  });
}
