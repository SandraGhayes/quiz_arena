import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/providers/pass_and_play_game.dart';
import 'package:quiz_arena/screens/pass_and_play/pass_and_play_game_screen.dart';
import 'package:quiz_arena/screens/pass_and_play/pass_and_play_setup_screen.dart';
import 'package:quiz_arena/screens/pass_and_play/question_view.dart';
import 'package:quiz_arena/services/question_source.dart';

import '../../helpers/member3_fakes.dart';

void _setScreenSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

const Size _phone = Size(400, 800);
const Size _phoneLandscape = Size(800, 400);
const Size _tablet = Size(1000, 1300);

void main() {
  group('PassAndPlaySetupScreen (validation)', () {
    late FakeQuestionSource source;

    setUp(() {
      source = FakeQuestionSource();
    });

    Future<void> pumpSetup(WidgetTester tester) async {
      _setScreenSize(tester, const Size(500, 1600));
      await tester.pumpWidget(
        Provider<QuestionSource>.value(
          value: source,
          child: const MaterialApp(home: PassAndPlaySetupScreen()),
        ),
      );
    }

    Finder nameField(int player) => find.byType(TextFormField).at(player - 1);
    Finder countField() => find.byType(TextFormField).last;

    Future<void> tapStart(WidgetTester tester) async {
      await tester.tap(find.text('Start game'));
      await tester.pump();
    }

    testWidgets('a player name is required', (tester) async {
      await pumpSetup(tester);

      await tester.enterText(nameField(2), '   ');
      await tapStart(tester);

      expect(find.text('Please enter a name'), findsOneWidget);
      expect(source.calls, 0);
    });

    testWidgets('player names must be different, ignoring case',
        (tester) async {
      await pumpSetup(tester);

      await tester.enterText(nameField(1), 'Omar');
      await tester.enterText(nameField(2), 'OMAR ');
      await tapStart(tester);

      expect(find.text('Each player needs a different name'), findsOneWidget);
      expect(source.calls, 0);
    });

    testWidgets('2, 3 or 4 players can be picked', (tester) async {
      await pumpSetup(tester);
      expect(find.byType(TextFormField), findsNWidgets(3)); // 2 names + count

      await tester.tap(find.text('4'));
      await tester.pump();
      expect(find.byType(TextFormField), findsNWidgets(5));
      expect(find.text('Player 4'), findsWidgets);

      await tester.tap(find.text('3'));
      await tester.pump();
      expect(find.byType(TextFormField), findsNWidgets(4));
      expect(find.text('Player 4'), findsNothing);
    });

    testWidgets('names longer than 15 characters are cut off', (tester) async {
      await pumpSetup(tester);

      await tester.enterText(nameField(1), 'A very long player name');
      await tester.pump();

      TextFormField field = tester.widget(nameField(1));
      expect(field.controller!.text.length, 15);
    });

    for (final (String input, String error) in [
      ('4', 'Choose between 5 and 50 questions.'),
      ('51', 'Choose between 5 and 50 questions.'),
      ('', 'Please enter the number of questions.'),
      ('ten', 'Please enter a whole number.'),
    ]) {
      testWidgets('"$input" questions is refused', (tester) async {
        await pumpSetup(tester);

        await tester.enterText(countField(), input);
        await tapStart(tester);

        expect(find.text(error), findsOneWidget);
        expect(source.calls, 0);
      });
    }

    testWidgets('valid settings start the game with them', (tester) async {
      await pumpSetup(tester);

      await tester.enterText(nameField(1), 'Omar');
      await tester.enterText(nameField(2), 'Sara');
      await tester.enterText(countField(), '5');
      await tester.tap(find.text('Hard'));
      await tester.pump();
      await tapStart(tester);
      await tester.pumpAndSettle();

      expect(find.byType(PassAndPlayGameScreen), findsOneWidget);
      expect(source.lastAmount, 5);
      expect(source.lastDifficulty, 'hard');
      expect(find.text('Pass the phone to'), findsOneWidget);
      expect(find.text('Omar'), findsOneWidget);
    });

    testWidgets('50 questions is allowed', (tester) async {
      await pumpSetup(tester);

      await tester.enterText(countField(), '50');
      await tapStart(tester);
      await tester.pumpAndSettle();

      expect(source.lastAmount, 50);
    });
  });

  group('QuestionView', () {
    Question question = makeQuestion(1);
    String? tapped;

    Future<void> pumpQuestion(
      WidgetTester tester, {
      bool answered = false,
      String? selected,
      int secondsLeft = 12,
    }) {
      tapped = null;
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: QuestionView(
              playerName: 'Omar',
              question: question,
              questionNumber: 2,
              totalQuestions: 10,
              timeLimitSeconds: 20,
              secondsLeft: secondsLeft,
              score: 280,
              answered: answered,
              selectedAnswer: selected,
              onAnswer: (answer) => tapped = answer,
            ),
          ),
        ),
      );
    }

    testWidgets('shows the question, four answers, timer and score',
        (tester) async {
      _setScreenSize(tester, _phone);
      await pumpQuestion(tester);

      expect(find.text("Omar's turn"), findsOneWidget);
      expect(find.text('Question 2 of 10'), findsOneWidget);
      expect(find.text('Question 1'), findsOneWidget);
      expect(find.text('280 pts'), findsOneWidget);
      expect(find.text('12s'), findsOneWidget);
      for (String answer in question.answers) {
        expect(find.text(answer), findsOneWidget);
      }
    });

    testWidgets('tapping an answer reports it', (tester) async {
      _setScreenSize(tester, _phone);
      await pumpQuestion(tester);

      await tester.tap(find.text('right 1'));

      expect(tapped, 'right 1');
    });

    testWidgets('one column on a phone held upright', (tester) async {
      _setScreenSize(tester, _phone);
      await pumpQuestion(tester);

      expect(find.byKey(const ValueKey('answerColumn')), findsOneWidget);
      expect(find.byKey(const ValueKey('answerGrid')), findsNothing);
    });

    testWidgets('a 2x2 grid in landscape', (tester) async {
      _setScreenSize(tester, _phoneLandscape);
      await pumpQuestion(tester);

      expect(find.byKey(const ValueKey('answerGrid')), findsOneWidget);
      GridView grid = tester.widget(find.byKey(const ValueKey('answerGrid')));
      expect(
        (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
            .crossAxisCount,
        2,
      );
    });

    testWidgets('a 2x2 grid on a tablet', (tester) async {
      _setScreenSize(tester, _tablet);
      await pumpQuestion(tester);

      expect(find.byKey(const ValueKey('answerGrid')), findsOneWidget);
    });

    testWidgets('after answering only says right or wrong', (tester) async {
      _setScreenSize(tester, _phone);
      await pumpQuestion(tester, answered: true, selected: 'wrong 1 a');

      expect(find.text('Wrong!'), findsOneWidget);
      // Answers can't be changed any more.
      await tester.tap(find.text('right 1'), warnIfMissed: false);
      expect(tapped, isNull);
    });

    testWidgets('correct and time-up feedback', (tester) async {
      _setScreenSize(tester, _phone);
      await pumpQuestion(tester, answered: true, selected: 'right 1');
      expect(find.text('Correct!'), findsOneWidget);

      await pumpQuestion(tester, answered: true, selected: null);
      expect(find.text("Time's up!"), findsOneWidget);
    });

    testWidgets('the timer turns to the error colour in the last 5 seconds',
        (tester) async {
      _setScreenSize(tester, _phone);
      await pumpQuestion(tester, secondsLeft: 5);

      BuildContext context = tester.element(find.byType(QuestionView));
      LinearProgressIndicator bar = tester.widget(
        find.byType(LinearProgressIndicator),
      );
      expect(bar.color, Theme.of(context).colorScheme.error);
      expect(bar.value, 0.25);
    });
  });

  group('PassAndPlayGameScreen', () {
    late PassAndPlayGame game;

    Future<void> pumpGame(WidgetTester tester, {int questions = 2}) async {
      game = PassAndPlayGame(
        playerNames: ['Omar', 'Sara'],
        questionCount: questions,
        questionSource: FakeQuestionSource(),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) =>
                          ChangeNotifierProvider<PassAndPlayGame>.value(
                        value: game,
                        child: const PassAndPlayGameScreen(),
                      ),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      // Load first: the loading spinner never stops animating.
      await game.loadQuestions();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    tearDown(() {
      game.dispose();
    });

    testWidgets('rotating the phone keeps the question and the timer',
        (tester) async {
      _setScreenSize(tester, _phone);
      await pumpGame(tester);

      await tester.tap(find.text("I'm ready"));
      await tester.pump();
      await tester.tap(find.text('right 1'));
      await tester.pump(PassAndPlayGame.feedbackTime);
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('Question 2 of 2'), findsOneWidget);
      expect(find.text('14s'), findsOneWidget);
      expect(find.byKey(const ValueKey('answerColumn')), findsOneWidget);

      // Rotate to landscape.
      _setScreenSize(tester, _phoneLandscape);
      await tester.pump();

      expect(find.byKey(const ValueKey('answerGrid')), findsOneWidget);
      expect(find.text('Question 2 of 2'), findsOneWidget);
      expect(find.text('14s'), findsOneWidget);
      expect(game.currentPlayer.answers, hasLength(1));

      await tester.pump(const Duration(seconds: 1));
      expect(find.text('13s'), findsOneWidget);
      game.timer.stop();
    });

    testWidgets('pressing back during a match asks first', (tester) async {
      _setScreenSize(tester, _phone);
      await pumpGame(tester);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Quit match?'), findsOneWidget);

      await tester.tap(find.text('Keep playing'));
      await tester.pumpAndSettle();
      expect(find.byType(PassAndPlayGameScreen), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quit'));
      await tester.pumpAndSettle();
      expect(find.byType(PassAndPlayGameScreen), findsNothing);
    });

    testWidgets('results show the winner and every answer', (tester) async {
      _setScreenSize(tester, const Size(500, 2000));
      await pumpGame(tester, questions: 1);

      await tester.tap(find.text("I'm ready"));
      await tester.pump();
      await tester.tap(find.text('right 1'));
      await tester.pump(PassAndPlayGame.feedbackTime);

      expect(find.text('Pass the phone to'), findsOneWidget);
      expect(find.text('Sara'), findsOneWidget);
      await tester.tap(find.text("I'm ready"));
      await tester.pump();
      await tester.tap(find.text('wrong 1 a'));
      await tester.pump(PassAndPlayGame.feedbackTime);

      expect(find.text('Omar wins!'), findsOneWidget);
      expect(find.text('Standings'), findsOneWidget);
      expect(find.textContaining('1/1 correct'), findsOneWidget);
      expect(find.textContaining('0/1 correct'), findsOneWidget);
      expect(find.text('Answer: right 1'), findsOneWidget);

      await tester.tap(find.text('1. Question 1'));
      await tester.pumpAndSettle();
      expect(find.text('wrong 1 a'), findsOneWidget);
    });

    testWidgets('a draw shows "It\'s a tie!"', (tester) async {
      _setScreenSize(tester, const Size(500, 2000));
      await pumpGame(tester, questions: 1);

      for (int turn = 0; turn < 2; turn++) {
        await tester.tap(find.text("I'm ready"));
        await tester.pump();
        await tester.pump(const Duration(seconds: 20));
        await tester.pump(PassAndPlayGame.feedbackTime);
      }

      expect(find.text("It's a tie!"), findsOneWidget);
      expect(find.text('Omar & Sara'), findsOneWidget);
    });

    testWidgets('a loading error can be retried', (tester) async {
      _setScreenSize(tester, _phone);
      FakeQuestionSource source = FakeQuestionSource()..fail = true;
      game = PassAndPlayGame(
        playerNames: ['Omar', 'Sara'],
        questionCount: 5,
        questionSource: source,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider<PassAndPlayGame>.value(
            value: game,
            child: const PassAndPlayGameScreen(),
          ),
        ),
      );
      await game.loadQuestions();
      await tester.pump();
      expect(find.text('Could not load questions. Please try again.'),
          findsOneWidget);

      source.fail = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(find.text('Pass the phone to'), findsOneWidget);
    });
  });
}
