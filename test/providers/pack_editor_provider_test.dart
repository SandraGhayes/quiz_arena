import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/question_pack.dart';
import 'package:quiz_arena/providers/pack_editor_provider.dart';
import 'package:quiz_arena/services/pack_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/pack_test_data.dart';
import '../helpers/test_database.dart';

void main() {
  late Database db;
  late PackRepository repository;

  setUp(() async {
    db = await openTestDatabase();
    repository = PackRepository(() async => db);
  });

  tearDown(() async {
    await db.close();
  });

  test('a new pack starts empty and unchanged', () {
    PackEditorProvider editor = PackEditorProvider(repository);

    expect(editor.isEditing, isFalse);
    expect(editor.title, '');
    expect(editor.questions, isEmpty);
    expect(editor.hasChanges, isFalse);
  });

  test('adding, replacing and removing questions', () {
    PackEditorProvider editor = PackEditorProvider(repository);

    editor.addQuestion(makePackQuestion('Q1'));
    editor.addQuestion(makePackQuestion('Q2'));
    editor.replaceQuestion(0, makePackQuestion('Q1 changed'));
    editor.removeQuestion(1);

    expect(editor.questions.map((q) => q.text), ['Q1 changed']);
    expect(editor.hasChanges, isTrue);
  });

  test('reordering moves a question down and up', () {
    PackEditorProvider editor = PackEditorProvider(repository);
    for (String text in ['A', 'B', 'C']) {
      editor.addQuestion(makePackQuestion(text));
    }

    editor.reorderQuestion(0, 2);
    expect(editor.questions.map((q) => q.text), ['B', 'C', 'A']);

    editor.reorderQuestion(2, 0);
    expect(editor.questions.map((q) => q.text), ['A', 'B', 'C']);
  });

  test('saving a new pack stores it with its author', () async {
    PackEditorProvider editor = PackEditorProvider(
      repository,
      authorUid: 'user-1',
    );
    editor.setTitle('Flutter Basics');
    editor.addQuestion(makePackQuestion('What is Flutter?'));

    QuestionPack? saved = await editor.save();

    expect(saved, isNotNull);
    expect(editor.hasChanges, isFalse);
    expect(editor.errors, isEmpty);
    QuestionPack loaded = (await repository.getPack(saved!.id))!;
    expect(loaded.title, 'Flutter Basics');
    expect(loaded.authorUid, 'user-1');
    expect(loaded.questionCount, 1);
  });

  test('saving an invalid pack shows errors and saves nothing', () async {
    PackEditorProvider editor = PackEditorProvider(repository);
    editor.setTitle('');

    QuestionPack? saved = await editor.save();

    expect(saved, isNull);
    expect(editor.errors, isNotEmpty);
    expect(editor.isSaving, isFalse);
    expect(await repository.listPacks(), isEmpty);
  });

  test('changing the pack clears the old errors', () async {
    PackEditorProvider editor = PackEditorProvider(repository);
    await editor.save();
    expect(editor.errors, isNotEmpty);

    editor.setTitle('Flutter Basics');

    expect(editor.errors, isEmpty);
  });

  test('editing an existing pack starts with its data and updates it',
      () async {
    QuestionPack created = await repository.createPack(
      title: 'Flutter Basics',
      description: 'Easy questions',
      questions: [makePackQuestion('What is Flutter?')],
    );
    PackEditorProvider editor = PackEditorProvider(repository, pack: created);

    expect(editor.isEditing, isTrue);
    expect(editor.title, 'Flutter Basics');
    expect(editor.description, 'Easy questions');
    expect(editor.questions, hasLength(1));

    editor.setTitle('Flutter Advanced');
    editor.addQuestion(makePackQuestion('What is a widget?'));
    await editor.save();

    QuestionPack loaded = (await repository.getPack(created.id))!;
    expect(loaded.title, 'Flutter Advanced');
    expect(loaded.questionCount, 2);
    expect(await repository.listPacks(), hasLength(1));
  });
}
