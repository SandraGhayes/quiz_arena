import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/models/solo_game_summary.dart';
import 'package:quiz_arena/models/trivia_category.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/screens/solo/game_setup_screen.dart';
import 'package:quiz_arena/screens/solo/solo_results_view.dart';
import 'package:quiz_arena/services/api_question_source.dart';
import 'package:quiz_arena/services/auth_service.dart';
import 'package:quiz_arena/services/question_source.dart';
import 'package:quiz_arena/services/solo_result_saver.dart';
import 'package:quiz_arena/services/trivia_api.dart';

// Plays a whole solo game: setup, every question, results, save.
// Questions, login and saving are fakes, so no internet or Firebase is
// needed. The test ends when the result is handed to SoloResultSaver.
// Queueing it for the leaderboard while offline (the pending_scores table)
// belongs to the offline sync part and is not covered here.
//
// Run on a device: flutter test integration_test/solo_game_test.dart

class _FakeCategories extends ApiQuestionSource {
  _FakeCategories() : super(TriviaApi(Dio()));

  @override
  Future<List<TriviaCategory>> getCategories() async => const [
    TriviaCategory(id: 25, name: 'Art'),
  ];
}

class _FakeQuestionSource implements QuestionSource {
  int? lastAmount;

  @override
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  }) async {
    lastAmount = amount;
    return [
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
}

class _FakeSaver implements SoloResultSaver {
  final List<SoloGameSummary> saved = [];

  @override
  String newGameId() => 'game1';

  @override
  Future<void> save(SoloGameSummary summary) async => saved.add(summary);
}

class _FakeUser extends Fake implements User {
  @override
  String get uid => 'user1';

  @override
  bool get isAnonymous => false;
}

class _FakeAuthRepository extends Fake implements AuthRepository {}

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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a full solo game ends on the results and is saved once', (
    tester,
  ) async {
    final questions = _FakeQuestionSource();
    final saver = _FakeSaver();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiQuestionSource>.value(value: _FakeCategories()),
          Provider<QuestionSource>.value(value: questions),
          ChangeNotifierProvider<AuthViewModel>(
            lazy: false,
            create: (context) => AuthViewModel(
              authStateChanges: Stream.value(_FakeUser()),
              authRepository: _FakeAuthRepository(),
            ),
          ),
        ],
        child: MaterialApp(
          home: GameSetupScreen(createResultSaver: () => saver),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), '5');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await _tap(tester, 'Start game');

    // Right, 50/50 then right, skip, wrong, right.
    await _waitFor(tester, find.text('Question 1 of 5'));
    expect(questions.lastAmount, 5);
    await _tap(tester, 'right 1');

    await _waitFor(tester, find.text('Question 2 of 5'));
    await _tap(tester, '50/50');
    await tester.pump();
    expect(find.textContaining('wrong 2'), findsOneWidget);
    await _tap(tester, 'right 2');

    await _waitFor(tester, find.text('Question 3 of 5'));
    await _tap(tester, 'Skip');

    await _waitFor(tester, find.text('Question 4 of 5'));
    await _tap(tester, 'wrong 4 a');

    await _waitFor(tester, find.text('Question 5 of 5'));
    await _tap(tester, 'right 5');

    await _waitFor(tester, find.byType(SoloResultsView));
    await tester.pumpAndSettle();

    final summary = saver.saved.single;
    expect(summary.gameId, 'game1');
    expect(summary.uid, 'user1');
    expect(summary.totalQuestions, 5);
    expect(summary.correct, 3);
    expect(summary.bestStreak, 2);
    // 3 x 100 plus 10 for the streak, and 0 to 50 speed bonus for each
    // right answer.
    expect(summary.points, inInclusiveRange(310, 460));

    expect(find.text('${summary.points} points'), findsOneWidget);
    expect(
      find.text('Saved to your history and the leaderboards.'),
      findsOneWidget,
    );
  });
}
