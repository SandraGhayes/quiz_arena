import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/challenge.dart';
import 'package:quiz_arena/models/trivia_category.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/providers/challenges_provider.dart';
import 'package:quiz_arena/providers/notification_coordinator.dart';
import 'package:quiz_arena/providers/settings_provider.dart';
import 'package:quiz_arena/screens/challenges/challenge_details_screen.dart';
import 'package:quiz_arena/screens/home_screen.dart';
import 'package:quiz_arena/screens/solo/game_setup_screen.dart';
import 'package:quiz_arena/services/api_question_source.dart';
import 'package:quiz_arena/services/daily_challenge_store.dart';
import 'package:quiz_arena/services/play_history_source.dart';
import 'package:quiz_arena/services/trivia_api.dart';
import 'package:quiz_arena/theme/app_theme.dart';

import '../../helpers/home_fakes.dart';
import '../../helpers/member3_fakes.dart';
import '../../helpers/memory_settings_store.dart';
import '../../helpers/notification_fakes.dart';

/// A category list with nothing in it, so no network is needed.
class _NoCategories extends ApiQuestionSource {
  _NoCategories() : super(TriviaApi(Dio()));

  @override
  Future<List<TriviaCategory>> getCategories() async => const [];
}

/// The home screen with the notification system connected to fakes.
class _App {
  final FakeNotificationService service = FakeNotificationService();
  final MemoryNotificationStateStore store = MemoryNotificationStateStore();
  final FakeChallengeService challenges = FakeChallengeService();
  final StreamController<User?> session = StreamController<User?>();
  final FakeDailyStore daily = FakeDailyStore();
  final FakePlayHistory history = FakePlayHistory();
  late final SettingsProvider settings = SettingsProvider(
    store: MemorySettingsStore(),
  );
  late final NotificationCoordinator coordinator = NotificationCoordinator(
    service: service,
    store: store,
    settings: settings,
  );

  Future<void> pump(
    WidgetTester tester, {
    bool guest = false,
    List<Challenge> first = const [],
  }) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthViewModel(
      authStateChanges: Stream.value(FakeUser(uid: 'bob', isAnonymous: guest)),
      userService: FakeUserService(),
    );
    final provider = ChallengesProvider(
      uid: 'bob',
      questionSource: FakeQuestionSource(),
      challengeService: challenges,
      userService: FakeUserService(),
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthViewModel>.value(value: auth),
          ChangeNotifierProvider<ChallengesProvider>.value(value: provider),
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
          ChangeNotifierProvider<NotificationCoordinator>.value(
            value: coordinator,
          ),
          Provider<ApiQuestionSource>.value(value: _NoCategories()),
          Provider<PlayHistorySource>.value(value: history),
          Provider<DailyChallengeStore>.value(value: daily),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const HomeScreen()),
      ),
    );
    // A tap that started the app opens a screen that waits for the
    // challenges (a spinner that never settles), so just let time pass.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    challenges.challenges.add(first);
    await tester.pumpAndSettle();
  }

  Future<void> send(WidgetTester tester, List<Challenge> list) async {
    challenges.challenges.add(list);
    await tester.pumpAndSettle();
    await tester.runAsync(() => coordinator.idle);
  }
}

void main() {
  testWidgets('a friend\'s new challenge is shown as a notification', (
    tester,
  ) async {
    final app = _App();
    await app.pump(tester);

    await app.send(tester, [makeChallenge(id: 'c1')]);

    expect(app.service.shown, hasLength(1));
    expect(app.service.shown.single.payload, 'challenge:c1');
  });

  testWidgets('a guest gets no challenge notifications', (tester) async {
    final app = _App();
    await app.pump(tester, guest: true);

    await app.send(tester, [makeChallenge(id: 'c1')]);

    expect(app.service.shown, isEmpty);
  });

  testWidgets('the reminders are planned when Home opens', (tester) async {
    final app = _App();
    await app.pump(tester);
    await tester.runAsync(() => app.coordinator.idle);

    expect(app.service.scheduled, contains(1));
  });

  testWidgets('tapping a challenge notification opens its details', (
    tester,
  ) async {
    final app = _App();
    await app.pump(tester, first: [makeChallenge(id: 'c1')]);

    app.service.tap('challenge:c1');
    await tester.pumpAndSettle();

    expect(find.byType(ChallengeDetailsScreen), findsOneWidget);
  });

  testWidgets('tapping the daily reminder opens the daily challenge', (
    tester,
  ) async {
    final app = _App();
    await app.pump(tester);

    app.service.tap('daily');
    await tester.pumpAndSettle();

    expect(find.byType(GameSetupScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('startDaily')), findsOneWidget);
  });

  testWidgets('the daily reminder does not reopen a finished challenge', (
    tester,
  ) async {
    final app = _App();
    app.daily.lastDone['bob'] = '2000-01-01';
    await app.pump(tester);
    await tester.runAsync(() async {});
    final home = app.coordinator.home!;
    await home.markDailyDone();

    app.service.tap('daily');
    await tester.pumpAndSettle();

    expect(find.byType(GameSetupScreen), findsNothing);
  });

  testWidgets('a tap that started the app opens once Home is up', (
    tester,
  ) async {
    final app = _App();
    app.service.launched = 'challenge:c1';

    await app.pump(tester, first: [makeChallenge(id: 'c1')]);
    await tester.pumpAndSettle();

    expect(find.byType(ChallengeDetailsScreen), findsOneWidget);
  });

  testWidgets('a tap from inside a game goes back to a clean stack first', (
    tester,
  ) async {
    final app = _App();
    await app.pump(tester, first: [makeChallenge(id: 'c1')]);
    await tester.tap(find.text('Solo'));
    await tester.pumpAndSettle();
    expect(find.byType(GameSetupScreen), findsOneWidget);

    app.service.tap('challenge:c1');
    await tester.pumpAndSettle();

    expect(find.byType(GameSetupScreen), findsNothing);
    expect(find.byType(ChallengeDetailsScreen), findsOneWidget);
  });

  testWidgets('leaving Home cancels the reminders', (tester) async {
    final app = _App();
    await app.pump(tester);
    await tester.runAsync(() => app.coordinator.idle);
    expect(app.service.scheduled, isNotEmpty);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => app.coordinator.idle);

    expect(app.service.scheduled, isEmpty);
  });
}
