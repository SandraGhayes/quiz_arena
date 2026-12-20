import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/screens/pass_and_play/pass_and_play_setup_screen.dart';
import 'package:quiz_arena/services/question_source.dart';

import '../test/helpers/member3_fakes.dart';

// A whole pass-and-play match on one phone: setup with 3 players, every
// player's turn, a screen rotation in the middle of a turn, then the
// results. Questions come from a fake source, so no internet is needed.
//
// Run on a device: flutter test integration_test/pass_and_play_test.dart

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

/// Plays one turn of 5 questions; [correct] says which ones are right.
Future<void> _playTurn(
  WidgetTester tester,
  String name,
  List<bool> correct,
) async {
  await _waitFor(tester, find.text(name));
  expect(find.text('Pass the phone to'), findsOneWidget);
  await _tap(tester, "I'm ready");

  for (int i = 1; i <= correct.length; i++) {
    await _waitFor(tester, find.text('Question $i of ${correct.length}'));
    expect(find.text("$name's turn"), findsOneWidget);
    await _tap(tester, correct[i - 1] ? rightAnswer(i) : wrongAnswer(i));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('three friends play a full pass-and-play match', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    FakeQuestionSource questions = FakeQuestionSource();
    await tester.pumpWidget(
      Provider<QuestionSource>.value(
        value: questions,
        child: const MaterialApp(home: PassAndPlaySetupScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Setup: 3 players, 5 questions.
    await _tap(tester, '3');
    await tester.pump();
    List<Finder> fields = [
      for (int i = 0; i < 4; i++) find.byType(TextFormField).at(i),
    ];
    await tester.enterText(fields[0], 'Omar');
    await tester.enterText(fields[1], 'Sara');
    await tester.enterText(fields[2], 'Ali');
    await tester.enterText(fields[3], '5');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    // The button is below the fold, and a ListView only builds what is
    // close to the screen, so scroll down to it first.
    await tester.scrollUntilVisible(
      find.text('Start game'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await _tap(tester, 'Start game');

    await _playTurn(tester, 'Omar', [true, true, true, true, true]);
    await _playTurn(tester, 'Sara', [true, false, true, false, false]);

    // Ali rotates the phone in the middle of question 2.
    await _waitFor(tester, find.text('Ali'));
    await _tap(tester, "I'm ready");
    await _waitFor(tester, find.text('Question 1 of 5'));
    await _tap(tester, rightAnswer(1));
    await _waitFor(tester, find.text('Question 2 of 5'));
    expect(find.byKey(const ValueKey('answerColumn')), findsOneWidget);
    // Let the countdown run for a bit first.
    await _waitFor(tester, find.text('18s'));

    tester.view.physicalSize = const Size(2340, 1080);
    await tester.pump();
    expect(find.byKey(const ValueKey('answerGrid')), findsOneWidget);
    expect(find.text('Question 2 of 5'), findsOneWidget);
    expect(find.text("Ali's turn"), findsOneWidget);
    // The timer kept going instead of starting again at 20.
    expect(find.text('20s'), findsNothing);
    expect(find.text('19s'), findsNothing);

    tester.view.physicalSize = const Size(1080, 2340);
    await tester.pump();
    await _tap(tester, wrongAnswer(2));
    for (int i = 3; i <= 5; i++) {
      await _waitFor(tester, find.text('Question $i of 5'));
      await _tap(tester, wrongAnswer(i));
    }

    // Results: Omar got everything right.
    await _waitFor(tester, find.text('Omar wins!'));
    await tester.pumpAndSettle();
    expect(questions.lastAmount, 5);
    expect(find.text('Standings'), findsOneWidget);
    expect(find.textContaining('5/5 correct'), findsOneWidget);
    expect(find.textContaining('2/5 correct'), findsOneWidget);
    expect(find.textContaining('1/5 correct'), findsOneWidget);

    // Play again starts a new match with the same players.
    await _tap(tester, 'Play again');
    await _waitFor(tester, find.text('Pass the phone to'));
    expect(find.text('Omar'), findsOneWidget);
    expect(questions.calls, 2);
  });
}
