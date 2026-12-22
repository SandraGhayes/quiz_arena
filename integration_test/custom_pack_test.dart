import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/question_pack.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/screens/packs/pack_editor_screen.dart';
import 'package:quiz_arena/screens/packs/pack_list_screen.dart';
import 'package:quiz_arena/screens/solo/solo_game_screen.dart';
import 'package:quiz_arena/screens/solo/solo_results_view.dart';
import 'package:quiz_arena/services/local_database.dart';
import 'package:quiz_arena/services/pack_repository.dart';
import 'package:quiz_arena/services/pack_sharing.dart';
import 'package:quiz_arena/services/shared_pack_store.dart';
import 'package:quiz_arena/theme/app_theme.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

import '../test/helpers/account_test_fakes.dart';

// Custom question packs from start to end, through the real pack screens:
//   1. write a pack, save it, change a question, play it
//   2. player A shares a pack; player B downloads and plays it, but can't
//      edit it
//
// Each player has an encrypted database file of their own, like two phones.
// Firestore is fake_cloud_firestore behind the real FirestoreSharedPackStore,
// and the login is a fake, so no internet or Firebase is needed.
//
// Run on a device: flutter test integration_test/custom_pack_test.dart

class _FakeUser extends Fake implements User {
  _FakeUser(this.uid);

  @override
  final String uid;

  @override
  bool get isAnonymous => false;
}

/// One player on their own phone.
class _Phone {
  _Phone(this.uid, this.nickname, this.db);

  final String uid;
  final String nickname;
  final Database db;

  late final PackRepository packs = PackRepository(() async => db);

  static Future<_Phone> create(String uid, String nickname) async {
    String path = join(await getDatabasesPath(), 'custom_pack_test_$uid.db');
    await deleteDatabase(path);
    Database db = await openDatabase(
      path,
      password: 'integration-test',
      version: LocalDatabase.version,
      onConfigure: LocalDatabase.configure,
      onCreate: LocalDatabase.createTables,
      onUpgrade: LocalDatabase.upgradeTables,
    );
    return _Phone(uid, nickname, db);
  }

  /// Shows the question packs of this player.
  Future<void> open(WidgetTester tester, FakeFirebaseFirestore server) async {
    await tester.pumpWidget(
      MultiProvider(
        key: ValueKey(uid),
        providers: [
          Provider<PackRepository>.value(value: packs),
          Provider<PackSharing>.value(
            value: PackSharing(
              packs: packs,
              store: FirestoreSharedPackStore(server),
              nicknameOf: (uid) async => nickname,
            ),
          ),
          ChangeNotifierProvider<AuthViewModel>(
            lazy: false,
            create: (context) => AuthViewModel(
              authStateChanges: Stream.value(_FakeUser(uid)),
              userService: TestAccountUserService(null),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (context) => const PackListScreen(),
                    ),
                  ),
                  child: Text('Packs of $nickname'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Packs of $nickname'));
    await _waitFor(tester, find.textContaining('You have no question packs'));
    await tester.pumpAndSettle();
  }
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

Future<void> _closeKeyboard(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

/// Scrolls the page to [finder]: the forms only build what is near the
/// screen.
Future<void> _show(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    100,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String label, String value) async {
  Finder field = find.widgetWithText(TextFormField, label);
  await _show(tester, field);
  await tester.enterText(field, value);
  await _closeKeyboard(tester);
}

/// Adds a question whose right answer is option A.
Future<void> _addQuestion(
  WidgetTester tester,
  int number,
  String text,
  List<String> options,
) async {
  await _show(tester, find.text('Add question'));
  await tester.tap(find.text('Add question'));
  await tester.pumpAndSettle();
  await _enter(tester, 'Question $number', text);
  for (int i = 0; i < options.length; i++) {
    await _enter(tester, 'Option ${'ABCD'[i]}', options[i]);
  }
  await tester.tap(find.text('Done'));
  await tester.pumpAndSettle();
}

/// Writes a pack with [questions] (text to options, right answer first).
Future<void> _createPack(
  WidgetTester tester,
  String title,
  Map<String, List<String>> questions,
) async {
  await tester.tap(find.text('New pack'));
  await tester.pumpAndSettle();
  await _enter(tester, 'Title', title);
  int number = 1;
  for (MapEntry<String, List<String>> question in questions.entries) {
    await _addQuestion(tester, number, question.key, question.value);
    number++;
  }
  await tester.tap(find.widgetWithText(TextButton, 'Save'));
  await _waitFor(tester, find.byTooltip('Play'));
  await tester.pumpAndSettle();
}

Future<void> _openMenu(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Pack options'));
  await tester.pumpAndSettle();
}

/// Plays the running game. Questions come in a random order, so the right
/// answer is looked up by the question on screen. Returns the questions seen.
Future<Set<String>> _playAll(
  WidgetTester tester,
  Map<String, String> rightAnswers,
) async {
  Set<String> seen = {};
  int total = rightAnswers.length;
  for (int number = 1; number <= total; number++) {
    await _waitFor(tester, find.text('Question $number of $total'));
    String question = rightAnswers.keys.singleWhere(
      (text) => find.text(text).evaluate().isNotEmpty,
    );
    seen.add(question);
    Finder answer = find.text(rightAnswers[question]!);
    await tester.ensureVisible(answer);
    await tester.pump();
    await tester.tap(answer);
  }
  await _waitFor(tester, find.byType(SoloResultsView));
  await tester.pumpAndSettle();
  return seen;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseFirestore server;
  late _Phone alice;
  late _Phone bob;

  setUp(() async {
    server = FakeFirebaseFirestore();
    alice = await _Phone.create('player-a', 'Alice');
    bob = await _Phone.create('player-b', 'Bob');
  });

  tearDown(() async {
    await alice.db.close();
    await bob.db.close();
  });

  testWidgets('a pack is written, saved, changed and played', (tester) async {
    await alice.open(tester, server);
    await _createPack(tester, 'Space', {
      'Which planet is red?': ['Mars', 'Venus', 'Saturn', 'Uranus'],
      'What orbits the Earth?': ['The Moon', 'The Sun', 'Pluto', 'Jupiter'],
      'Which star is closest?': ['Sirius', 'Vega', 'The Sun', 'Rigel'],
    });
    expect(find.text('Space'), findsOneWidget);
    expect(find.text('3 questions'), findsOneWidget);

    // The third question has the wrong answer marked. Fix it.
    await tester.tap(find.text('Space'));
    await tester.pumpAndSettle();
    expect(find.text('Edit pack'), findsOneWidget);
    await _show(tester, find.text('3. Which star is closest?'));
    await tester.tap(find.text('3. Which star is closest?'));
    await tester.pumpAndSettle();
    await _enter(tester, 'Question 3', 'Which star is closest to Earth?');
    await _show(tester, find.byTooltip('Mark option C as correct'));
    await tester.tap(find.byTooltip('Mark option C as correct'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await _waitFor(tester, find.byTooltip('Play'));
    await tester.pumpAndSettle();

    // It is still one pack, and the database has the new question.
    QuestionPack saved = (await alice.packs.listPacks(
      ownerUid: alice.uid,
    )).single;
    expect(saved.title, 'Space');
    expect(saved.questions.map((question) => question.text), [
      'Which planet is red?',
      'What orbits the Earth?',
      'Which star is closest to Earth?',
    ]);
    expect(saved.questions.last.correctAnswer, 'The Sun');
    expect(saved.questions.last.incorrectAnswers, ['Sirius', 'Vega', 'Rigel']);

    await tester.tap(find.byTooltip('Play'));
    Set<String> played = await _playAll(tester, {
      'Which planet is red?': 'Mars',
      'What orbits the Earth?': 'The Moon',
      'Which star is closest to Earth?': 'The Sun',
    });

    expect(played, contains('Which star is closest to Earth?'));
    expect(played, hasLength(3));
    expect(find.textContaining('Correct: 3', findRichText: true), findsWidgets);
    expect(find.textContaining('Wrong: 0', findRichText: true), findsWidgets);
    expect(
      find.text('Custom pack games do not count on the leaderboards.'),
      findsOneWidget,
    );
    expect(await alice.db.query('pending_scores'), isEmpty);
  });

  testWidgets('a shared pack can be downloaded and played, but not edited', (
    tester,
  ) async {
    const Map<String, List<String>> questions = {
      'What is the capital of Egypt?': ['Cairo', 'Giza', 'Luxor', 'Aswan'],
      'What is the capital of France?': ['Paris', 'Lyon', 'Nice', 'Lille'],
    };

    // Alice writes a pack and shares it.
    await alice.open(tester, server);
    await _createPack(tester, 'Capitals', questions);
    await _openMenu(tester);
    await tester.tap(find.text('Share'));
    await _waitFor(tester, find.text('2 questions · shared'));
    expect((await server.collection('packs').get()).docs, hasLength(1));

    // Bob, on another phone, finds it and downloads it.
    await bob.open(tester, server);
    await tester.tap(find.byTooltip('Browse shared packs'));
    await _waitFor(tester, find.text('Capitals'));
    await tester.pumpAndSettle();
    expect(find.text('2 questions · by Alice'), findsOneWidget);
    await tester.tap(find.text('Download'));
    await _waitFor(tester, find.text('Update'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _waitFor(tester, find.text('2 questions · by Alice'));

    QuestionPack copy = (await bob.packs.listPacks(ownerUid: bob.uid)).single;
    expect(copy.isDownloaded, isTrue);
    expect(copy.authorUid, alice.uid);
    expect(copy.questions.map((question) => question.options), [
      ...questions.values,
    ]);

    // He can't edit or share it, from the menu or in the database.
    await _openMenu(tester);
    expect(find.text('Delete'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Share'), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await expectLater(
      bob.packs.updatePack(copy.copyWith(title: 'Hacked')),
      throwsStateError,
    );
    expect((await bob.packs.getPack(copy.id))!.title, 'Capitals');

    // Tapping it starts a game instead of opening the editor.
    await tester.tap(find.text('Capitals'));
    await _waitFor(tester, find.byType(SoloGameScreen));
    expect(find.byType(PackEditorScreen), findsNothing);
    Set<String> played = await _playAll(tester, {
      for (MapEntry<String, List<String>> question in questions.entries)
        question.key: question.value.first,
    });

    expect(played, questions.keys.toSet());
    expect(find.textContaining('Correct: 2', findRichText: true), findsWidgets);
  });
}
