import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/challenge.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/providers/challenges_provider.dart';
import 'package:quiz_arena/screens/challenges/challenges_screen.dart';
import 'package:quiz_arena/models/trivia_category.dart';
import 'package:quiz_arena/providers/solo_game.dart';
import 'package:quiz_arena/screens/pass_and_play/pass_and_play_setup_screen.dart';
import 'package:quiz_arena/screens/pass_and_play/question_view.dart';
import 'package:quiz_arena/screens/solo/game_setup_screen.dart';
import 'package:quiz_arena/screens/solo/solo_question_view.dart';
import 'package:quiz_arena/screens/solo/solo_results_view.dart';
import 'package:quiz_arena/services/api_question_source.dart';
import 'package:quiz_arena/services/question_source.dart';
import 'package:quiz_arena/services/trivia_api.dart';
import 'package:quiz_arena/theme/app_theme.dart';

import '../helpers/member3_fakes.dart';

/// Requirement #1 asks for an app that looks consistent on phones and larger
/// screens. These tests put the game screens in the hardest conditions we
/// support (the smallest phone, a phone on its side, a tablet, dark mode and
/// the biggest text size) and check that nothing overflows or fails to build.
class _Variant {
  final String name;
  final Size size;
  final bool dark;
  final double textScale;

  const _Variant(this.name, this.size, {this.dark = false, this.textScale = 1});
}

const _variants = [
  _Variant('small phone', Size(320, 568)),
  _Variant(
    'small phone, dark, large text',
    Size(320, 568),
    dark: true,
    textScale: 2,
  ),
  _Variant('phone on its side', Size(800, 400), textScale: 1.3),
  _Variant('tablet, dark', Size(1024, 768), dark: true),
];

const _longText =
    'Which of the following long-standing scientific institutions was '
    'originally founded in the seventeenth century to promote experimental '
    'science across the whole of Europe?';

List<Question> _questions() => [
  for (int i = 0; i < 3; i++)
    Question(
      text: _longText,
      category: 'Science and Nature',
      difficulty: 'easy',
      correctAnswer:
          'The Royal Society of London for Improving Natural Knowledge',
      incorrectAnswers: const [
        'The Academie des Sciences in Paris',
        'The Prussian Academy of Sciences',
        'The Accademia dei Lincei in Rome',
      ],
    ),
];

class _Source implements QuestionSource {
  @override
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  }) async => _questions();
}

class _Categories extends ApiQuestionSource {
  _Categories() : super(TriviaApi(Dio()));

  @override
  Future<List<TriviaCategory>> getCategories() async => const [
    TriviaCategory(id: 9, name: 'General Knowledge'),
    TriviaCategory(id: 17, name: 'Science and Nature'),
  ];
}

Future<void> _show(WidgetTester tester, _Variant variant, Widget child) {
  tester.view.physicalSize = variant.size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApiQuestionSource>.value(value: _Categories()),
        Provider<QuestionSource>.value(value: _Source()),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: variant.dark ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(variant.textScale)),
          child: child!,
        ),
        home: Scaffold(body: child),
      ),
    ),
  );
}

/// Fails with the whole Flutter message (it names the widget that overflowed).
void _expectNoProblem(WidgetTester tester) {
  final problem = tester.takeException();
  expect(problem, isNull, reason: problem?.toString());
}

/// Scrolls until [target] is on screen: a player must always be able to
/// reach the button, however small the screen or large the text.
Future<void> _reach(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  expect(target, findsOneWidget);
}

Future<SoloGame> _startedGame(WidgetTester tester) async {
  final game = SoloGame(questionSource: _Source(), questionCount: 3);
  await game.start();
  await tester.pump(SoloGame.countdownTime);
  return game;
}

Future<void> _end(WidgetTester tester, SoloGame game) async {
  await tester.pumpWidget(const SizedBox());
  game.dispose();
  await tester.pump(SoloGame.feedbackTime);
}

void main() {
  for (final variant in _variants) {
    group(variant.name, () {
      testWidgets('solo setup', (tester) async {
        await _show(tester, variant, const GameSetupScreen());
        await tester.pumpAndSettle();

        await _reach(tester, find.text('Start game'));
        _expectNoProblem(tester);
      });

      testWidgets('solo question', (tester) async {
        final game = await _startedGame(tester);
        await _show(
          tester,
          variant,
          ChangeNotifierProvider.value(
            value: game,
            child: Consumer<SoloGame>(
              builder: (context, game, child) => SoloQuestionView(game: game),
            ),
          ),
        );
        await tester.pump();

        expect(find.text(_longText), findsOneWidget);
        _expectNoProblem(tester);
        await _end(tester, game);
      });

      testWidgets('solo question after answering', (tester) async {
        final game = await _startedGame(tester);
        await _show(
          tester,
          variant,
          ChangeNotifierProvider.value(
            value: game,
            child: Consumer<SoloGame>(
              builder: (context, game, child) => SoloQuestionView(game: game),
            ),
          ),
        );
        game.chooseAnswer('The Academie des Sciences in Paris');
        await tester.pump();

        _expectNoProblem(tester);
        await _end(tester, game);
      });

      testWidgets('solo results', (tester) async {
        final game = await _startedGame(tester);
        for (int i = 0; i < 3; i++) {
          game.chooseAnswer('The Prussian Academy of Sciences');
          await tester.pump(SoloGame.feedbackTime);
        }
        await _show(
          tester,
          variant,
          SoloResultsView(game: game, onPlayAgain: () {}, onHome: () {}),
        );
        await tester.pump();

        await _reach(tester, find.text('Play again'));
        _expectNoProblem(tester);
        await _end(tester, game);
      });

      testWidgets('pass and play setup', (tester) async {
        await _show(tester, variant, const PassAndPlaySetupScreen());
        await tester.pump();

        await _reach(tester, find.text('Start game'));
        _expectNoProblem(tester);
      });

      testWidgets('pass and play question', (tester) async {
        final question = _questions().first;
        await _show(
          tester,
          variant,
          QuestionView(
            playerName: 'A player with a long name',
            question: question,
            questionNumber: 2,
            totalQuestions: 10,
            timeLimitSeconds: 20,
            secondsLeft: 4,
            score: 1280,
            answered: false,
            selectedAnswer: null,
            onAnswer: (answer) {},
          ),
        );
        await tester.pump();

        expect(find.text(_longText), findsOneWidget);
        _expectNoProblem(tester);
      });
      testWidgets('challenge list', (tester) async {
        final service = FakeChallengeService();
        final provider = ChallengesProvider(
          uid: 'bob',
          questionSource: FakeQuestionSource(),
          challengeService: service,
          userService: FakeUserService(),
        );
        addTearDown(provider.dispose);
        await _show(
          tester,
          variant,
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthViewModel>(
                create: (context) => AuthViewModel(
                  authStateChanges: Stream<User?>.value(FakeUser(uid: 'bob')),
                  userService: FakeUserService()..addUser('bob', 'Me'),
                ),
              ),
              ChangeNotifierProvider<ChallengesProvider>.value(value: provider),
            ],
            child: const ChallengesScreen(),
          ),
        );
        service.challenges.add([
          makeChallenge(id: 'new'),
          makeChallenge(
            id: 'done',
            status: Challenge.completed,
            winnerUid: 'bob',
          ),
        ]);
        await tester.pump();
        await tester.pump();

        _expectNoProblem(tester);
      });
    });
  }
}
