import 'package:dio/dio.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/game_result.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/models/solo_game_summary.dart';
import 'package:quiz_arena/models/trivia_category.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/screens/history/history_screen.dart';
import 'package:quiz_arena/screens/solo/game_setup_screen.dart';
import 'package:quiz_arena/screens/solo/solo_results_view.dart';
import 'package:quiz_arena/services/api/api_exceptions.dart';
import 'package:quiz_arena/services/api_question_source.dart';
import 'package:quiz_arena/services/local_database.dart';
import 'package:quiz_arena/services/pending_score_store.dart';
import 'package:quiz_arena/services/question_source.dart';
import 'package:quiz_arena/services/result_service.dart';
import 'package:quiz_arena/services/solo_result_saver.dart';
import 'package:quiz_arena/services/trivia_api.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

import '../test/helpers/account_test_fakes.dart';

// A solo game from setup to the History screen, with the real encrypted
// local database in a file of its own. The upload fails, so the game must be
// kept on the phone: one row in matches, every answer in match_answers and
// one row in pending_scores.
//
// Questions, login and Firestore are fakes: no internet or Firebase needed.
//
// Run on a device: flutter test integration_test/solo_history_test.dart

class _FakeCategories extends ApiQuestionSource {
  _FakeCategories() : super(TriviaApi(Dio()));

  @override
  Future<List<TriviaCategory>> getCategories() async => const [
    TriviaCategory(id: 25, name: 'Art'),
  ];
}

class _FakeQuestionSource implements QuestionSource {
  @override
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  }) async => [
    for (int i = 1; i <= amount; i++)
      Question(
        text: 'Text of question $i',
        category: 'Art',
        difficulty: 'easy',
        correctAnswer: 'right $i',
        incorrectAnswers: ['wrong $i a', 'wrong $i b', 'wrong $i c'],
      ),
  ];
}

class _OfflineSaver implements SoloResultSaver {
  int attempts = 0;

  @override
  String newGameId() => 'history-game-1';

  @override
  Future<void> save(SoloGameSummary summary) async {
    attempts++;
    throw const NoInternetException();
  }
}

class _OfflineResults extends ResultService {
  _OfflineResults() : super(db: FakeFirebaseFirestore());

  @override
  Future<List<GameResult>> getMyResults(String uid) async {
    throw Exception('unavailable');
  }
}

class _TestDatabase extends LocalDatabase {
  _TestDatabase(this._db) : super(password: () async => '');

  final Database _db;

  @override
  Future<Database> get database async => _db;
}

Future<Database> _openDatabase() async {
  String path = join(await getDatabasesPath(), 'solo_history_test.db');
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

/// Pumps until [finder] finds something. pumpAndSettle can't be used during
/// a question, because the countdown never settles.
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
  await tester.ensureVisible(find.text(text));
  await tester.pump();
  await tester.tap(find.text(text));
}

/// Stands in for the home screen: opens the two real screens.
class _Start extends StatelessWidget {
  const _Start({required this.saver});

  final SoloResultSaver saver;

  void _open(BuildContext context, Widget screen) {
    Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (context) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () =>
                  _open(context, GameSetupScreen(createResultSaver: () => saver)),
              child: const Text('Open solo'),
            ),
            TextButton(
              onPressed: () =>
                  _open(context, HistoryScreen(service: _OfflineResults())),
              child: const Text('Open history'),
            ),
          ],
        ),
      ),
    );
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Database db;

  setUp(() async {
    db = await _openDatabase();
  });

  tearDown(() => db.close());

  testWidgets('a finished game is stored with its answers and is in History', (
    tester,
  ) async {
    _OfflineSaver saver = _OfflineSaver();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiQuestionSource>.value(value: _FakeCategories()),
          Provider<QuestionSource>.value(value: _FakeQuestionSource()),
          Provider<LocalDatabase>.value(value: _TestDatabase(db)),
          Provider<PendingScoreStore>.value(
            value: PendingScoreStore(() async => db),
          ),
          ChangeNotifierProvider<AuthViewModel>(
            lazy: false,
            create: (context) => AuthViewModel(
              authStateChanges: Stream.value(TestAccountUser()),
              userService: TestAccountUserService(savedTestProfile),
            ),
          ),
        ],
        child: MaterialApp(home: _Start(saver: saver)),
      ),
    );
    await tester.pumpAndSettle();

    await _tap(tester, 'Open solo');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '5');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await _tap(tester, 'Start game');

    // Right, wrong, skip, right, right.
    List<String> taps = ['right 1', 'wrong 2 a', 'Skip', 'right 4', 'right 5'];
    for (int i = 0; i < taps.length; i++) {
      await _waitFor(tester, find.text('Question ${i + 1} of 5'));
      await _tap(tester, taps[i]);
    }
    await _waitFor(tester, find.byType(SoloResultsView));
    await _waitFor(
      tester,
      find.text('Saved to your history and the leaderboards.'),
    );

    // The game itself.
    Map<String, Object?> match = (await db.query('matches')).single;
    expect(match['id'], 'history-game-1');
    expect(match['player_uid'], 'test-player');
    expect(match['mode'], 'solo');
    expect(match['correct'], 3);
    expect(match['total_questions'], 5);
    expect(match['best_streak'], 2);

    // Every answer, in order.
    List<Map<String, Object?>> answers = await db.query(
      'match_answers',
      orderBy: 'question_index',
    );
    expect(answers.map((row) => row['match_id']).toSet(), {'history-game-1'});
    expect(answers.map((row) => row['question_index']), [0, 1, 2, 3, 4]);
    expect(answers.map((row) => row['question_text']), [
      for (int i = 1; i <= 5; i++) 'Text of question $i',
    ]);
    expect(answers.map((row) => row['correct_answer']), [
      for (int i = 1; i <= 5; i++) 'right $i',
    ]);
    expect(answers.map((row) => row['chosen_answer']), [
      'right 1',
      'wrong 2 a',
      null,
      'right 4',
      'right 5',
    ]);
    expect(answers.map((row) => row['is_correct']), [1, 0, 0, 1, 1]);

    // Time and points of each answer add up to those of the game.
    int totalTime = 0;
    int totalPoints = 0;
    for (Map<String, Object?> row in answers) {
      int timeMs = row['time_ms'] as int;
      int points = row['points'] as int;
      expect(timeMs, inExclusiveRange(0, 20000));
      expect(points, row['is_correct'] == 1 ? greaterThanOrEqualTo(100) : 0);
      totalTime += timeMs;
      totalPoints += points;
    }
    expect(match['time_ms'], totalTime);
    expect(match['points'], totalPoints);

    // One upload was tried, and exactly one is waiting.
    expect(saver.attempts, 1);
    Map<String, Object?> pending = (await db.query('pending_scores')).single;
    expect(pending['match_id'], 'history-game-1');
    expect(pending['uid'], 'test-player');
    expect(pending['attempts'], 1);

    await tester.scrollUntilVisible(find.text('Home'), 300);
    await _tap(tester, 'Home');
    await tester.pumpAndSettle();
    await _tap(tester, 'Open history');
    await _waitFor(tester, find.text('Solo game'));
    await tester.pumpAndSettle();

    expect(find.text('Solo game'), findsOneWidget);
    expect(
      find.textContaining('Waiting to upload · 3/5 correct'),
      findsOneWidget,
    );
    expect(find.text('$totalPoints pts'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_upload), findsOneWidget);

    // Looking at the history saves and uploads nothing more.
    expect(saver.attempts, 1);
    expect(await db.query('matches'), hasLength(1));
    expect(await db.query('match_answers'), hasLength(5));
    expect(await db.query('pending_scores'), hasLength(1));
  });
}
