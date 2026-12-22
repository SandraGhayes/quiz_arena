import 'package:quiz_arena/models/question_pack.dart';
import 'package:quiz_arena/services/pack_repository.dart';
import 'package:quiz_arena/utils/pack_validator.dart';

class FakePackRepository extends PackRepository {
  FakePackRepository([List<QuestionPack> packs = const []])
    : packs = List.of(packs),
      super(() => throw UnimplementedError('FakePackRepository has no database'));

  final List<QuestionPack> packs;
  int created = 0;
  int updated = 0;
  String? lastOwnerUid;

  @override
  Future<List<QuestionPack>> listPacks({String? ownerUid}) async {
    return List.of(packs);
  }

  @override
  Future<QuestionPack> createPack({
    required String title,
    String? description,
    required List<PackQuestion> questions,
    String? authorUid,
    String? authorNickname,
    String? ownerUid,
  }) async {
    DateTime now = DateTime(2026, 12, 22);
    String? cleanDescription = description?.trim();
    QuestionPack pack = QuestionPack(
      id: 'new-pack-${created + 1}',
      title: title.trim(),
      description: (cleanDescription == null || cleanDescription.isEmpty)
          ? null
          : cleanDescription,
      authorUid: authorUid,
      authorNickname: authorNickname,
      createdAt: now,
      updatedAt: now,
      questions: questions,
    );
    _check(pack);
    created++;
    lastOwnerUid = ownerUid;
    packs.insert(0, pack);
    return pack;
  }

  @override
  Future<QuestionPack> updatePack(QuestionPack pack) async {
    if (!pack.canEdit) {
      throw StateError('Downloaded packs cannot be edited.');
    }
    _check(pack);
    updated++;
    int index = packs.indexWhere((p) => p.id == pack.id);
    packs[index] = pack;
    return pack;
  }

  @override
  Future<void> deletePack(String id) async {
    packs.removeWhere((pack) => pack.id == id);
  }

  @override
  Future<void> markShared(
    String id, {
    required bool shared,
    String? authorUid,
    String? authorNickname,
  }) async {
    int index = packs.indexWhere((pack) => pack.id == id);
    QuestionPack pack = packs[index];
    packs[index] = QuestionPack(
      id: pack.id,
      title: pack.title,
      description: pack.description,
      authorUid: authorUid ?? pack.authorUid,
      authorNickname: authorNickname ?? pack.authorNickname,
      isShared: shared,
      createdAt: pack.createdAt,
      updatedAt: pack.updatedAt,
      questions: pack.questions,
    );
  }

  @override
  Future<QuestionPack> saveDownloadedPack(
    QuestionPack shared, {
    String? ownerUid,
  }) async {
    QuestionPack pack = QuestionPack(
      id: shared.id,
      title: shared.title,
      description: shared.description,
      authorUid: shared.authorUid,
      authorNickname: shared.authorNickname,
      isDownloaded: true,
      createdAt: shared.createdAt,
      updatedAt: shared.updatedAt,
      questions: shared.questions,
    );
    packs.removeWhere((saved) => saved.id == pack.id);
    packs.insert(0, pack);
    return pack;
  }

  void _check(QuestionPack pack) {
    List<String> errors = PackValidator.validatePack(pack);
    if (errors.isNotEmpty) {
      throw PackValidationException(errors);
    }
  }
}
