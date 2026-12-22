import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/models/solo_game_summary.dart';
import 'package:quiz_arena/models/trivia_category.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/screens/solo/game_setup_screen.dart';
import 'package:quiz_arena/screens/solo/solo_results_view.dart';
import 'package:quiz_arena/services/api/api_exceptions.dart';
import 'package:quiz_arena/services/api_question_source.dart';
import 'package:quiz_arena/services/auth_service.dart';
import 'package:quiz_arena/services/cached_question_source.dart';
import 'package:quiz_arena/services/local_database.dart';
import 'package:quiz_arena/services/pending_score_store.dart';
import 'package:quiz_arena/services/question_cache.dart';
import 'package:quiz_arena/services/question_source.dart';
import 'package:quiz_arena/services/score_sync.dart';
import 'package:quiz_arena/services/solo_result_saver.dart';
import 'package:quiz_arena/services/trivia_api.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

// Offline mode from start to end, with the real local database:
// questions are saved while online, a solo game is played offline from the
// saved questions, its score waits in pending_scores, and it is uploaded
// once when the connection comes back.
//
// The trivia API, the login and Firestore are fakes, so the phone does not
// need internet. The fake server keeps one result per game id, like
// ResultService does with results/{gameId}_{uid}.
//
// Run on a device: flutter test integration_test/offline_score_sync_test.dart

class _FakeApi extends ApiQuestionSource {
  _FakeApi() : super(TriviaApi(Dio()));

  bool online = true;

  @override
  Future<List<TriviaCategory>> getCategories() async => const [
    TriviaCategory(id: 25, name: 'Art'),
  ];

  @override
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  }) async {
    if (!online) {
      throw const NoInternetException();
    }
    return [
      for (int i = 1; i <= amount; i++)
        Question(
          text: 'Saved question $i',
          category: 'Art',
          difficulty: 'easy',
          correctAnswer: 'right $i',
          incorrectAnswers: ['wrong $i a', 'wrong $i b', 'wrong $i c'],
        ),
    ];
  }
}

class _FakeServer implements SoloResultSaver {
  bool online = false;
  bool loseNextReply = false;
  int attempts = 0;
  int pointsAdded = 0;
  final Map<String, SoloGameSummary> results = {};

  @override
  String newGameId() => 'offline-game-1';

  @override
  Future<void> save(SoloGameSummary summary) async {
    attempts++;
    if (!online) {
      throw const NoInternetException();
    }
    String id = '${summary.gameId}_${summary.uid}';
    if (!results.containsKey(id)) {
      results[id] = summary;
      pointsAdded += summary.points;
    }
    if (loseNextReply) {
      loseNextReply = false;
      throw const RequestTimeoutException();
    }
  }
}

class _FakeUser extends Fake implements User {
  @override
  String get uid => 'user1';

  @override
  bool get isAnonymous => false;
}

class _FakeAuthRepository extends Fake implements AuthRepository {}

Future<Database> _openDatabase() async {
  String path = join(await getDatabasesPath(), 'offline_score_sync_test.db');
  await deleteDatabase(path);
  return openDatabase(
    path,
    password: 'integration-test',
    version: LocalDatabase.version,
    onConfigure: LocalDatabase.configure,
    onCreate: LocalDatabase.createTables,
    onUpgrade: LocalDatabase.upgradeTables,
  );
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

Future<void> _waitUntil(
  WidgetTester tester,
  Future<bool> Function() condition,
) async {
  for (int i = 0; i < 100; i++) {
    if (await condition()) {
      return;
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
  fail('The condition was never met');
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late _FakeApi api;
  late _FakeServer server;
  late PendingScoreStore pendingScores;
  late ScoreSync scoreSync;
  late StreamController<List<ConnectivityResult>> connectivity;

  setUp(() async {
    db = await _openDatabase();
    api = _FakeApi();
    server = _FakeServer();
    pendingScores = PendingScoreStore(() async => db);
    scoreSync = ScoreSync(
      store: pendingScores,
      createUploader: () => server,
      canUpload: (uid) => true,
    );
    connectivity = StreamController<List<ConnectivityResult>>.broadcast();
  });

  tearDown(() async {
    await scoreSync.dispose();
    await connectivity.close();
    await db.close();
  });

  testWidgets('a game played offline is uploaded once after reconnecting', (
    tester,
  ) async {
    CachedQuestionSource questions = CachedQuestionSource(
      inner: api,
      cache: QuestionCache(() async => db),
    );

    await tester.runAsync(() => questions.getQuestions(amount: 5));
    api.online = false;
    scoreSync.start(connectivity.stream);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiQuestionSource>.value(value: api),
          Provider<QuestionSource>.value(value: questions),
          Provider<PendingScoreStore>.value(value: pendingScores),
          Provider<ScoreSync>.value(value: scoreSync),
          ChangeNotifierProvider<AuthViewModel>(
            lazy: false,
            create: (context) => AuthViewModel(
              authStateChanges: Stream.value(_FakeUser()),
              authRepository: _FakeAuthRepository(),
            ),
          ),
        ],
        child: MaterialApp(
          home: GameSetupScreen(createResultSaver: () => server),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), '5');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Start game'));

    for (int number = 1; number <= 5; number++) {
      await _waitFor(tester, find.text('Question $number of 5'));
      Finder rightAnswer = find.textContaining(RegExp(r'^right \d+$'));
      await _waitFor(tester, rightAnswer);
      await _tap(tester, rightAnswer.first);
    }

    await _waitFor(tester, find.byType(SoloResultsView));
    await _waitUntil(tester, () async => await pendingScores.count() == 1);

    expect(server.results, isEmpty);
    expect(await db.query('cached_questions', where: 'used = 1'), hasLength(5));
    List<Map<String, Object?>> match = await db.query('matches');
    expect(match.single['id'], 'offline-game-1');
    expect(match.single['correct'], 5);
    expect(await db.query('match_answers'), hasLength(5));

    server.online = true;
    connectivity.add([ConnectivityResult.wifi]);
    await _waitUntil(tester, () async => await pendingScores.count() == 0);

    SoloGameSummary uploaded = server.results.values.single;
    expect(uploaded.gameId, 'offline-game-1');
    expect(uploaded.uid, 'user1');
    expect(uploaded.correct, 5);
    expect(uploaded.points, match.single['points']);
    expect(server.pointsAdded, uploaded.points);

    int attemptsBefore = server.attempts;
    connectivity.add([ConnectivityResult.wifi]);
    await tester.runAsync(scoreSync.syncNow);

    expect(server.attempts, attemptsBefore);
    expect(server.results, hasLength(1));
    expect(server.pointsAdded, uploaded.points);
    expect(await db.query('matches'), hasLength(1));
  });

  testWidgets('an upload whose reply is lost is retried but counted once', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await pendingScores.add(
        const SoloGameSummary(
          gameId: 'lost-reply-game',
          uid: 'user1',
          category: 'Art',
          difficulty: 'easy',
          points: 420,
          correct: 4,
          totalQuestions: 5,
          timeMs: 31000,
          bestStreak: 3,
        ),
      );
      server.online = true;
      server.loseNextReply = true;

      expect(await scoreSync.syncNow(), 0);
      expect(await pendingScores.count(), 1);
      expect(server.results, hasLength(1));

      expect(await scoreSync.syncNow(), 1);
      expect(await pendingScores.count(), 0);
      expect(server.attempts, 2);
      expect(server.results, hasLength(1));
      expect(server.pointsAdded, 420);
    });
  });
}
