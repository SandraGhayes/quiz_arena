import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/question_pack.dart';

abstract class SharedPackStore {
  Future<void> upload(QuestionPack pack);

  Future<void> remove(String packId);

  Future<List<QuestionPack>> fetchShared();
}

class FirestoreSharedPackStore implements SharedPackStore {
  static const String collection = 'packs';
  static const int fetchLimit = 50;

  FirestoreSharedPackStore([this._injectedDb]);

  final FirebaseFirestore? _injectedDb;

  FirebaseFirestore get _db => _injectedDb ?? FirebaseFirestore.instance;

  @override
  Future<void> upload(QuestionPack pack) {
    return _db.collection(collection).doc(pack.id).set(toFirestore(pack));
  }

  @override
  Future<void> remove(String packId) {
    return _db.collection(collection).doc(packId).delete();
  }

  @override
  Future<List<QuestionPack>> fetchShared() async {
    QuerySnapshot<Map<String, dynamic>> snapshot = await _db
        .collection(collection)
        .orderBy('updatedAt', descending: true)
        .limit(fetchLimit)
        // From the server only: without internet the cache is empty, which
        // would read as "nobody has shared a pack".
        .get(const GetOptions(source: Source.server));
    List<QuestionPack> packs = [];
    for (QueryDocumentSnapshot<Map<String, dynamic>> doc in snapshot.docs) {
      try {
        packs.add(fromFirestore(doc.id, doc.data()));
      } catch (e) {
        debugPrint('Skipped shared pack ${doc.id}: $e');
      }
    }
    return packs;
  }

  static Map<String, Object?> toFirestore(QuestionPack pack) {
    return {
      'title': pack.title,
      'description': pack.description,
      'authorUid': pack.authorUid,
      'authorNickname': pack.authorNickname,
      'questionCount': pack.questionCount,
      'createdAt': Timestamp.fromDate(pack.createdAt),
      'updatedAt': Timestamp.fromDate(pack.updatedAt),
      'questions': [
        for (PackQuestion question in pack.questions)
          {
            'text': question.text,
            'correctAnswer': question.correctAnswer,
            'incorrectAnswers': question.incorrectAnswers,
          },
      ],
    };
  }

  static QuestionPack fromFirestore(String id, Map<String, dynamic> data) {
    List<PackQuestion> questions = [
      for (Object? item in data['questions'] as List)
        _questionFrom(item as Map),
    ];
    return QuestionPack(
      id: id,
      title: data['title'] as String,
      description: data['description'] as String?,
      authorUid: data['authorUid'] as String?,
      authorNickname: data['authorNickname'] as String?,
      isShared: true,
      createdAt: _dateFrom(data['createdAt']),
      updatedAt: _dateFrom(data['updatedAt']),
      questions: questions,
    );
  }

  static PackQuestion _questionFrom(Map<dynamic, dynamic> map) {
    return PackQuestion(
      text: map['text'] as String,
      correctAnswer: map['correctAnswer'] as String,
      incorrectAnswers: List<String>.from(map['incorrectAnswers'] as List),
    );
  }

  static DateTime _dateFrom(Object? value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    return DateTime.fromMillisecondsSinceEpoch(0);
  }
}
