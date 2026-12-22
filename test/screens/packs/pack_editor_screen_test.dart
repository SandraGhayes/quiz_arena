import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/question_pack.dart';
import 'package:quiz_arena/screens/packs/pack_editor_screen.dart';
import 'package:quiz_arena/services/pack_repository.dart';
import 'package:quiz_arena/theme/app_theme.dart';

import '../../helpers/fake_pack_repository.dart';
import '../../helpers/pack_test_data.dart';

void main() {
  late FakePackRepository repository;
  late bool? result;

  Future<void> openEditor(WidgetTester tester, {QuestionPack? pack}) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    result = null;

    await tester.pumpWidget(
      Provider<PackRepository>.value(
        value: repository,
        child: MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (context) =>
                            PackEditorScreen(pack: pack, ownerUid: 'me'),
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  setUp(() {
    repository = FakePackRepository();
  });

  testWidgets('a title is required', (tester) async {
    await openEditor(tester);

    await tester.tap(find.text('Save pack'));
    await tester.pumpAndSettle();

    expect(find.text('Please enter a title for the pack.'), findsOneWidget);
    expect(repository.created, 0);
    expect(find.byType(PackEditorScreen), findsOneWidget);
  });

  testWidgets('a pack without questions shows the error and stays open', (
    tester,
  ) async {
    await openEditor(tester);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title'),
      'Empty pack',
    );
    await tester.tap(find.text('Save pack'));
    await tester.pumpAndSettle();

    expect(find.text('Add at least 1 question to the pack.'), findsOneWidget);
    expect(repository.created, 0);
    expect(find.byType(PackEditorScreen), findsOneWidget);
  });

  testWidgets('saving a new pack closes the editor and stores it', (
    tester,
  ) async {
    await openEditor(tester);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title'),
      'Flutter Basics',
    );
    await tester.tap(find.text('Add question'));
    await tester.pumpAndSettle();
    Finder fields = find.byType(TextFormField);
    List<String> values = ['What is Dart?', 'A language', 'A bird', 'A car', 'A game'];
    for (int i = 0; i < values.length; i++) {
      await tester.enterText(fields.at(i), values[i]);
    }
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(result, isTrue);
    expect(repository.created, 1);
    expect(repository.lastOwnerUid, 'me');
    QuestionPack saved = repository.packs.single;
    expect(saved.title, 'Flutter Basics');
    expect(saved.questions.single.correctAnswer, 'A language');
  });

  testWidgets('editing shows the pack and saves the changes', (tester) async {
    QuestionPack pack = makePack(
      questions: [makePackQuestion('First'), makePackQuestion('Second')],
    );
    repository = FakePackRepository([pack]);
    await openEditor(tester, pack: pack);

    expect(find.text('Edit pack'), findsOneWidget);
    expect(find.text('Questions (2)'), findsOneWidget);
    expect(find.text('1. First'), findsOneWidget);
    expect(find.text('2. Second'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove question').first);
    await tester.pumpAndSettle();
    expect(find.text('Questions (1)'), findsOneWidget);
    expect(find.text('1. Second'), findsOneWidget);

    await tester.tap(find.text('Save pack'));
    await tester.pumpAndSettle();

    expect(result, isTrue);
    expect(repository.updated, 1);
    expect(repository.packs.single.questions.map((q) => q.text), ['Second']);
  });

  testWidgets('a question can be changed, and a broken one is not accepted', (
    tester,
  ) async {
    QuestionPack pack = makePack(
      questions: [makePackQuestion('First'), makePackQuestion('Second')],
    );
    repository = FakePackRepository([pack]);
    await openEditor(tester, pack: pack);

    await tester.tap(find.text('2. Second'));
    await tester.pumpAndSettle();
    expect(find.text('Edit question'), findsOneWidget);

    Finder question = find.widgetWithText(TextFormField, 'Question 2');
    await tester.enterText(question, '');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter the question.'), findsOneWidget);

    await tester.enterText(question, 'Which one is a snake?');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Option B'),
      'Python',
    );
    await tester.tap(find.byTooltip('Mark option B as correct'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('1. First'), findsOneWidget);
    expect(find.text('2. Which one is a snake?'), findsOneWidget);
    expect(find.text('Answer: Python'), findsOneWidget);

    await tester.tap(find.text('Save pack'));
    await tester.pumpAndSettle();

    PackQuestion saved = repository.packs.single.questions.last;
    expect(saved.text, 'Which one is a snake?');
    expect(saved.correctAnswer, 'Python');
    expect(saved.incorrectAnswers, ['Dart', 'Swift', 'Java']);
  });

  testWidgets('the same question twice cannot be saved', (tester) async {
    QuestionPack pack = makePack(
      questions: [makePackQuestion('Same'), makePackQuestion('same')],
    );
    repository = FakePackRepository([pack]);
    await openEditor(tester, pack: pack);

    await tester.tap(find.text('Save pack'));
    await tester.pumpAndSettle();

    expect(repository.updated, 0);
    expect(find.byType(PackEditorScreen), findsOneWidget);
    expect(find.textContaining('Question 2'), findsOneWidget);
  });

  testWidgets('leaving with unsaved changes asks first', (tester) async {
    await openEditor(tester);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title'),
      'Not saved',
    );
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.byType(PackEditorScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();

    expect(find.byType(PackEditorScreen), findsNothing);
    expect(result, isFalse);
    expect(repository.created, 0);
  });

  testWidgets('leaving without changes does not ask', (tester) async {
    await openEditor(tester);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsNothing);
    expect(find.byType(PackEditorScreen), findsNothing);
  });
}
