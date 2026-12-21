import '../models/question_pack.dart';
import '../utils/pack_validator.dart';
import 'pack_repository.dart';
import 'shared_pack_store.dart';

class PackSharingException implements Exception {
  final String message;

  PackSharingException(this.message);

  @override
  String toString() => message;
}

class PackSharing {
  static const String fallbackNickname = 'Player';

  PackSharing({
    required this._packs,
    required this._store,
    required this._nicknameOf,
  });

  final PackRepository _packs;
  final SharedPackStore _store;
  final Future<String?> Function(String uid) _nicknameOf;

  Future<QuestionPack> share(QuestionPack pack, {required String uid}) async {
    if (!pack.canEdit) {
      throw PackSharingException('Downloaded packs cannot be shared again.');
    }
    String? author = pack.authorUid;
    if (author != null && author != uid) {
      throw PackSharingException('Only the author can share this pack.');
    }
    String nickname =
        await _nicknameOf(uid) ?? pack.authorNickname ?? fallbackNickname;
    QuestionPack shared = pack.sharedBy(uid: uid, nickname: nickname);

    await _store.upload(shared);
    await _packs.markShared(
      pack.id,
      shared: true,
      authorUid: uid,
      authorNickname: nickname,
    );
    return shared;
  }

  Future<QuestionPack> unshare(QuestionPack pack, {required String uid}) async {
    if (pack.authorUid != uid) {
      throw PackSharingException('Only the author can stop sharing this pack.');
    }
    await _store.remove(pack.id);
    await _packs.markShared(pack.id, shared: false);
    return pack.copyWith(isShared: false);
  }

  Future<List<QuestionPack>> browse({String? uid}) async {
    List<QuestionPack> packs = await _store.fetchShared();
    return packs
        .where(
          (pack) =>
              pack.authorUid != uid && PackValidator.validatePack(pack).isEmpty,
        )
        .toList();
  }

  Future<QuestionPack> download(QuestionPack pack, {String? ownerUid}) {
    return _packs.saveDownloadedPack(pack, ownerUid: ownerUid);
  }
}
