import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/question_pack.dart';
import 'package:quiz_arena/services/pack_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/pack_test_data.dart';
import '../helpers/test_database.dart';

void main() {
  late Database db;
  late DateTime clock;
  late int nextId;
  late PackRepository repository;

  setUp(() async {
    db = await openTestDatabase();
    clock = DateTime(2026, 12, 1, 10);
    nextId = 0;
    repository = PackRepository(
      () async => db,
      now: () => clock,
      newId: () => 'pack-${++nextId}',
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<QuestionPack> createSamplePack({String title = 'Flutter Basics'}) {
    return repository.createPack(
      title: title,
      description: 'Simple questions',
      authorUid: 'user-1',
      authorNickname: 'Ahmed',
      questions: [
        makePackQuestion('Which language does Flutter use?'),
        makePackQuestion(
          'Who makes Flutter?',
          correct: 'Google',
          wrong: ['Apple', 'Meta', 'Microsoft'],
        ),
      ],
    );
  }

  test('creates a pack with its questions in order', () async {
    QuestionPack created = await createSamplePack();

    QuestionPack? loaded = await repository.getPack(created.id);

    expect(loaded, isNotNull);
    expect(loaded!.title, 'Flutter Basics');
    expect(loaded.description, 'Simple questions');
    expect(loaded.authorNickname, 'Ahmed');
    expect(loaded.isShared, isFalse);
    expect(loaded.isDownloaded, isFalse);
    expect(loaded.questions.map((q) => q.text), [
      'Which language does Flutter use?',
      'Who makes Flutter?',
    ]);
    expect(loaded.questions[1].correctAnswer, 'Google');
    expect(loaded.questions[1].incorrectAnswers, ['Apple', 'Meta', 'Microsoft']);
  });

  test('removes extra spaces before saving', () async {
    QuestionPack created = await repository.createPack(
      title: '  Flutter Basics  ',
      description: '   ',
      questions: [
        makePackQuestion(
          '  What is Dart?  ',
          correct: ' A language ',
          wrong: [' A bird', 'A game ', ' A car '],
        ),
      ],
    );

    QuestionPack loaded = (await repository.getPack(created.id))!;

    expect(loaded.title, 'Flutter Basics');
    expect(loaded.description, isNull);
    expect(loaded.questions.single.text, 'What is Dart?');
    expect(loaded.questions.single.correctAnswer, 'A language');
    expect(loaded.questions.single.incorrectAnswers, ['A bird', 'A game', 'A car']);
  });

  test('does not save an invalid pack', () async {
    await expectLater(
      repository.createPack(title: '', questions: [makePackQuestion('Q')]),
      throwsA(isA<PackValidationException>()),
    );

    expect(await repository.listPacks(), isEmpty);
  });

  test('lists packs with the most recently changed first', () async {
    await createSamplePack(title: 'Old pack');
    clock = clock.add(const Duration(hours: 1));
    await createSamplePack(title: 'New pack');

    List<QuestionPack> packs = await repository.listPacks();

    expect(packs.map((p) => p.title), ['New pack', 'Old pack']);
    expect(packs.first.questionCount, 2);
  });

  test('returns null for a pack that does not exist', () async {
    expect(await repository.getPack('missing'), isNull);
  });

  test('editing changes the pack and replaces its questions', () async {
    QuestionPack created = await createSamplePack();
    clock = clock.add(const Duration(hours: 2));

    await repository.updatePack(
      created.copyWith(
        title: 'Flutter Advanced',
        questions: [makePackQuestion('What is a widget?')],
      ),
    );

    QuestionPack loaded = (await repository.getPack(created.id))!;
    expect(loaded.title, 'Flutter Advanced');
    expect(loaded.questions.map((q) => q.text), ['What is a widget?']);
    expect(loaded.createdAt, created.createdAt);
    expect(loaded.updatedAt.isAfter(created.updatedAt), isTrue);
    expect(await db.query('pack_questions'), hasLength(1));
  });

  test('an invalid edit leaves the saved pack unchanged', () async {
    QuestionPack created = await createSamplePack();

    await expectLater(
      repository.updatePack(created.copyWith(questions: [])),
      throwsA(isA<PackValidationException>()),
    );

    expect((await repository.getPack(created.id))!.questionCount, 2);
  });

  test('a downloaded pack cannot be edited', () async {
    QuestionPack created = await createSamplePack();
    await db.update(
      'question_packs',
      {'is_downloaded': 1},
      where: 'id = ?',
      whereArgs: [created.id],
    );
    QuestionPack downloaded = (await repository.getPack(created.id))!;

    expect(downloaded.canEdit, isFalse);
    await expectLater(
      repository.updatePack(downloaded.copyWith(title: 'Changed')),
      throwsStateError,
    );
  });

  test('deleting a pack also deletes its questions', () async {
    QuestionPack created = await createSamplePack();

    await repository.deletePack(created.id);

    expect(await repository.getPack(created.id), isNull);
    expect(await db.query('pack_questions'), isEmpty);
  });

  test('generated ids are 20 characters and different each time', () {
    String first = PackRepository.generateId();
    String second = PackRepository.generateId();

    expect(first, hasLength(20));
    expect(second, isNot(first));
  });
}
