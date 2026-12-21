import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/providers/profile_provider.dart';
import 'package:quiz_arena/screens/home_screen.dart';
import 'package:quiz_arena/services/daily_challenge_store.dart';
import 'package:quiz_arena/services/pending_score_store.dart';
import 'package:quiz_arena/services/score_sync.dart';
import 'package:quiz_arena/services/solo_result_saver.dart';
import 'package:quiz_arena/services/user_service.dart';
import 'package:quiz_arena/theme/app_theme.dart';

import '../../helpers/account_test_fakes.dart';
import '../../helpers/fake_solo_result_saver.dart';
import '../../helpers/home_fakes.dart';

/// Points waiting on the phone, set by the test.
class _Points extends PendingScoreStore {
  _Points() : super(() => throw UnimplementedError());

  int points = 0;

  @override
  Future<int> pendingPoints(String uid) async => points;
}

/// An upload that finishes when the test says so.
class _SlowSync extends ScoreSync {
  _SlowSync(PendingScoreStore store)
    : super(store: store, createUploader: _unused);

  static SoloResultSaver _unused() => FakeSoloResultSaver();

  final Completer<int> upload = Completer<int>();

  @override
  Future<int> syncNow() => upload.future;
}

Future<void> _pump(
  WidgetTester tester, {
  required User user,
  required TestAccountUserService users,
  required PendingScoreStore store,
  ScoreSync? sync,
}) async {
  final auth = AuthViewModel(
    authStateChanges: Stream<User?>.value(user),
    userService: users,
  );
  addTearDown(auth.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthViewModel>.value(value: auth),
        ChangeNotifierProvider<ProfileProvider>.value(
          value: auth.profileProvider,
        ),
        Provider<PendingScoreStore>.value(value: store),
        Provider<ScoreSync?>.value(value: sync),
        Provider<DailyChallengeStore>.value(value: FakeDailyStore()),
      ],
      child: MaterialApp(theme: AppTheme.light, home: const HomeScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _tab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('Profile reads the points again each time it is opened', (
    tester,
  ) async {
    _phone(tester);
    final store = _Points();
    await _pump(
      tester,
      user: TestAccountUser(isAnonymous: true),
      users: TestAccountUserService(null),
      store: store,
    );

    await tester.tap(_tab('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsOneWidget);

    // A game is played from Home while the Profile tab is kept.
    await tester.tap(_tab('Home'));
    await tester.pumpAndSettle();
    store.points = 556;
    await tester.tap(_tab('Profile'));
    await tester.pumpAndSettle();

    expect(find.text('556'), findsOneWidget);
  });

  testWidgets('a new account shows its points while they are uploading', (
    tester,
  ) async {
    _phone(tester);
    final store = _Points()..points = 556;
    final sync = _SlowSync(store);
    final users = TestAccountUserService(
      const UserProfile(
        uid: 'test-player',
        nickname: 'NewPlayer',
        nicknameLower: 'newplayer',
      ),
    );
    await _pump(
      tester,
      user: TestAccountUser(),
      users: users,
      store: store,
      sync: sync,
    );

    await tester.tap(_tab('Profile'));
    await tester.pump();
    await tester.pump();
    expect(find.text('556'), findsOneWidget);
    expect(find.text('0'), findsNothing);

    users.profile = const UserProfile(
      uid: 'test-player',
      nickname: 'NewPlayer',
      nicknameLower: 'newplayer',
      totalPoints: 556,
    );
    store.points = 0;
    sync.upload.complete(1);
    await tester.pumpAndSettle();

    expect(find.text('556'), findsOneWidget);
  });
}
