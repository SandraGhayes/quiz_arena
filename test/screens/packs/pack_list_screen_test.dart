import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/question_pack.dart';
import 'package:quiz_arena/screens/packs/pack_list_screen.dart';
import 'package:quiz_arena/services/pack_repository.dart';
import 'package:quiz_arena/theme/app_theme.dart';

import '../../helpers/fake_pack_repository.dart';
import '../../helpers/pack_test_data.dart';

QuestionPack downloadedPack() {
  DateTime time = DateTime(2026, 12, 2);
  return QuestionPack(
    id: 'downloaded-1',
    title: 'World Capitals',
    authorUid: 'friend',
    authorNickname: 'Sara',
    isDownloaded: true,
    createdAt: time,
    updatedAt: time,
    questions: [makePackQuestion('What is the capital of Egypt?')],
  );
}

Future<void> showList(WidgetTester tester, FakePackRepository repository) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    Provider<PackRepository>.value(
      value: repository,
      child: MaterialApp(theme: AppTheme.light, home: const PackListScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> openMenu(WidgetTester tester, String packTitle) async {
  Finder card = find.ancestor(
    of: find.text(packTitle),
    matching: find.byType(Card),
  );
  await tester.tap(
    find.descendant(of: card, matching: find.byTooltip('Pack options')),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows a hint when there are no packs', (tester) async {
    await showList(tester, FakePackRepository());

    expect(find.textContaining('You have no question packs yet.'), findsOneWidget);
    expect(find.text('New pack'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('lists packs with their question count and description', (
    tester,
  ) async {
    await showList(
      tester,
      FakePackRepository([
        makePack(
          description: 'Easy questions',
          questions: [makePackQuestion('Q1'), makePackQuestion('Q2')],
        ),
        downloadedPack(),
      ]),
    );

    expect(find.text('Flutter Basics'), findsOneWidget);
    expect(find.text('2 questions\nEasy questions'), findsOneWidget);
    expect(find.text('World Capitals'), findsOneWidget);
    expect(find.text('1 question · by Sara'), findsOneWidget);
    expect(find.byTooltip('Play'), findsNWidgets(2));
  });

  testWidgets('a downloaded pack can be deleted but not edited or shared', (
    tester,
  ) async {
    await showList(tester, FakePackRepository([downloadedPack()]));

    await openMenu(tester, 'World Capitals');

    expect(find.text('Delete'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Share'), findsNothing);
  });

  testWidgets('my own pack can be edited and shared', (tester) async {
    await showList(tester, FakePackRepository([makePack()]));

    await openMenu(tester, 'Flutter Basics');

    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('deleting asks first, then removes the pack', (tester) async {
    FakePackRepository repository = FakePackRepository([makePack()]);
    await showList(tester, repository);

    await openMenu(tester, 'Flutter Basics');
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete pack?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Flutter Basics'), findsOneWidget);
    expect(repository.packs, hasLength(1));

    await openMenu(tester, 'Flutter Basics');
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(repository.packs, isEmpty);
    expect(find.text('Deleted "Flutter Basics".'), findsOneWidget);
    expect(find.textContaining('You have no question packs yet.'), findsOneWidget);
  });

  testWidgets('a new pack written in the editor appears in the list', (
    tester,
  ) async {
    FakePackRepository repository = FakePackRepository();
    await showList(tester, repository);

    await tester.tap(find.text('New pack'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title'),
      'My Quiz',
    );

    await tester.tap(find.text('Add question'));
    await tester.pumpAndSettle();
    Finder fields = find.byType(TextFormField);
    List<String> values = ['What is 2 + 2?', '4', '3', '5', '22'];
    for (int i = 0; i < values.length; i++) {
      await tester.enterText(fields.at(i), values[i]);
    }
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('1. What is 2 + 2?'), findsOneWidget);
    await tester.tap(find.text('Save pack'));
    await tester.pumpAndSettle();

    expect(repository.created, 1);
    expect(find.text('My Quiz'), findsOneWidget);
    expect(find.text('1 question'), findsOneWidget);
  });
}
