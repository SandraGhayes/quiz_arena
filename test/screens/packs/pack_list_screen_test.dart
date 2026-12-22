import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/question_pack.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/screens/packs/pack_editor_screen.dart';
import 'package:quiz_arena/screens/packs/pack_list_screen.dart';
import 'package:quiz_arena/screens/solo/solo_game_screen.dart';
import 'package:quiz_arena/services/pack_repository.dart';
import 'package:quiz_arena/services/pack_sharing.dart';
import 'package:quiz_arena/theme/app_theme.dart';

import '../../helpers/account_test_fakes.dart';
import '../../helpers/fake_pack_repository.dart';
import '../../helpers/fake_shared_pack_store.dart';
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

/// The list with sharing available, for a signed-in account or a guest.
Future<void> showListWithSharing(
  WidgetTester tester,
  FakePackRepository repository,
  FakeSharedPackStore store, {
  bool guest = false,
}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<PackRepository>.value(value: repository),
        Provider<PackSharing>.value(
          value: PackSharing(
            packs: repository,
            store: store,
            nicknameOf: (uid) async => 'QuizMaster',
          ),
        ),
        ChangeNotifierProvider<AuthViewModel>(
          lazy: false,
          create: (context) => AuthViewModel(
            authStateChanges: Stream.value(TestAccountUser(isAnonymous: guest)),
            userService: TestAccountUserService(savedTestProfile),
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (context) => const PackListScreen()),
            ),
            child: const Text('Open packs'),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Open packs'));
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

  testWidgets('a pack can be opened from the list and changed', (tester) async {
    FakePackRepository repository = FakePackRepository([makePack()]);
    await showList(tester, repository);

    await tester.tap(find.text('Flutter Basics'));
    await tester.pumpAndSettle();
    expect(find.text('Edit pack'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title'),
      'Flutter Advanced',
    );
    await tester.tap(find.text('Save pack'));
    await tester.pumpAndSettle();

    expect(repository.updated, 1);
    expect(find.text('Flutter Advanced'), findsOneWidget);
    expect(find.text('Flutter Basics'), findsNothing);

    await openMenu(tester, 'Flutter Advanced');
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Flutter Advanced'), findsOneWidget);
    expect(find.text('1. Which language does Flutter use?'), findsOneWidget);
  });

  testWidgets('sharing uploads the pack and can be stopped again', (
    tester,
  ) async {
    FakePackRepository repository = FakePackRepository([makePack()]);
    FakeSharedPackStore store = FakeSharedPackStore();
    await showListWithSharing(tester, repository, store);

    await openMenu(tester, 'Flutter Basics');
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Shared "Flutter Basics". Other players can now download it.',
      ),
      findsOneWidget,
    );
    expect(find.text('1 question · shared'), findsOneWidget);
    expect(store.remote.values.single.authorUid, 'test-player');
    expect(store.remote.values.single.authorNickname, 'QuizMaster');
    expect(repository.packs.single.isShared, isTrue);

    await openMenu(tester, 'Flutter Basics');
    expect(find.text('Update shared copy'), findsOneWidget);
    await tester.tap(find.text('Stop sharing'));
    await tester.pumpAndSettle();

    expect(store.remote, isEmpty);
    expect(repository.packs.single.isShared, isFalse);
    expect(find.text('1 question'), findsOneWidget);
  });

  testWidgets('without internet sharing fails with a message', (tester) async {
    FakePackRepository repository = FakePackRepository([makePack()]);
    await showListWithSharing(
      tester,
      repository,
      FakeSharedPackStore()..offline = true,
    );

    await openMenu(tester, 'Flutter Basics');
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not share the pack.'), findsOneWidget);
    expect(repository.packs.single.isShared, isFalse);
  });

  testWidgets('a guest is asked to log in before sharing', (tester) async {
    FakePackRepository repository = FakePackRepository([makePack()]);
    FakeSharedPackStore store = FakeSharedPackStore();
    await showListWithSharing(tester, repository, store, guest: true);

    await openMenu(tester, 'Flutter Basics');
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();

    expect(find.text('Log in with an account to share packs.'), findsOneWidget);
    expect(store.remote, isEmpty);
    expect(repository.packs.single.isShared, isFalse);
  });

  testWidgets('a downloaded pack shows up in the list and opens as a game', (
    tester,
  ) async {
    FakePackRepository repository = FakePackRepository();
    FakeSharedPackStore store = FakeSharedPackStore();
    store.remote['p1'] = makeSharedPack('p1');
    await showListWithSharing(tester, repository, store);

    await tester.tap(find.byTooltip('Browse shared packs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Download'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Downloaded "World Capitals".'), findsOneWidget);
    expect(find.text('Update'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('1 question · by Sara'), findsOneWidget);

    // Tapping your own pack opens the editor, but this one is read-only.
    await tester.tap(find.text('World Capitals'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SoloGameScreen), findsOneWidget);
    expect(find.byType(PackEditorScreen), findsNothing);
  });
}
