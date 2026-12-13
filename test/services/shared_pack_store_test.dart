import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/question_pack.dart';
import 'package:quiz_arena/services/shared_pack_store.dart';

import '../helpers/fake_shared_pack_store.dart';

void main() {
  test('a pack survives the trip to Firestore and back', () {
    QuestionPack pack = makeSharedPack('pack-1');

    Map<String, Object?> data = FirestoreSharedPackStore.toFirestore(pack);
    QuestionPack back = FirestoreSharedPackStore.fromFirestore(
      'pack-1',
      Map<String, dynamic>.from(data),
    );

    expect(back.id, 'pack-1');
    expect(back.title, pack.title);
    expect(back.authorUid, 'other-user');
    expect(back.authorNickname, 'Sara');
    expect(back.createdAt, pack.createdAt);
    expect(back.updatedAt, pack.updatedAt);
    expect(back.isShared, isTrue);
    expect(back.isDownloaded, isFalse);
    expect(back.questions.single.text, 'What is the capital of Egypt?');
    expect(back.questions.single.correctAnswer, 'Cairo');
    expect(back.questions.single.incorrectAnswers, ['Alexandria', 'Giza', 'Luxor']);
  });

  test('stores dates as Firestore timestamps and the question count', () {
    Map<String, Object?> data = FirestoreSharedPackStore.toFirestore(
      makeSharedPack('pack-1'),
    );

    expect(data['createdAt'], isA<Timestamp>());
    expect(data['questionCount'], 1);
  });

  test('a document with missing fields is rejected', () {
    expect(
      () => FirestoreSharedPackStore.fromFirestore('bad', {'title': 'No questions'}),
      throwsA(anything),
    );
  });
}
