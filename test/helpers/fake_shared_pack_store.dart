import 'package:quiz_arena/models/question_pack.dart';
import 'package:quiz_arena/services/shared_pack_store.dart';

class FakeSharedPackStore implements SharedPackStore {
  final Map<String, QuestionPack> remote = {};
  bool offline = false;

  void _checkOnline() {
    if (offline) {
      throw Exception('No internet connection');
    }
  }

  @override
  Future<void> upload(QuestionPack pack) async {
    _checkOnline();
    remote[pack.id] = pack;
  }

  @override
  Future<void> remove(String packId) async {
    _checkOnline();
    remote.remove(packId);
  }

  @override
  Future<List<QuestionPack>> fetchShared() async {
    _checkOnline();
    return remote.values.toList();
  }
}

QuestionPack makeSharedPack(
  String id, {
  String authorUid = 'other-user',
  String title = 'World Capitals',
  List<PackQuestion>? questions,
}) {
  DateTime time = DateTime(2026, 12, 2);
  return QuestionPack(
    id: id,
    title: title,
    authorUid: authorUid,
    authorNickname: 'Sara',
    isShared: true,
    createdAt: time,
    updatedAt: time,
    questions:
        questions ??
        const [
          PackQuestion(
            text: 'What is the capital of Egypt?',
            correctAnswer: 'Cairo',
            incorrectAnswers: ['Alexandria', 'Giza', 'Luxor'],
          ),
        ],
  );
}
