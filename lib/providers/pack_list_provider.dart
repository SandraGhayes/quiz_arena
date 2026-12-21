import 'package:flutter/foundation.dart';

import '../models/question_pack.dart';
import '../services/pack_repository.dart';
import '../services/pack_sharing.dart';

class PackListProvider extends ChangeNotifier {
  PackListProvider(
    this._repository, {
    this._sharing,
    this._uid,
    this._ownerUid,
  });

  static const String loginToShare = 'Log in with an account to share packs.';

  final PackRepository _repository;
  final PackSharing? _sharing;
  final String? _uid;

  /// Whose packs to list: also set for guests, unlike [_uid].
  final String? _ownerUid;

  List<QuestionPack> packs = [];
  Set<String> busyPackIds = {};
  bool isLoading = false;
  String? error;
  bool _disposed = false;

  bool get canShare => _sharing != null && _uid != null;

  bool get canBrowse => _sharing != null;

  bool isBusy(QuestionPack pack) => busyPackIds.contains(pack.id);

  Future<void> load() async {
    isLoading = true;
    error = null;
    _notify();
    try {
      packs = await _repository.listPacks(ownerUid: _ownerUid);
    } catch (e) {
      error = 'Could not load your question packs.';
    }
    isLoading = false;
    _notify();
  }

  Future<String> share(QuestionPack pack) async {
    PackSharing? sharing = _sharing;
    String? uid = _uid;
    if (sharing == null || uid == null) {
      return loginToShare;
    }
    bool wasShared = pack.isShared;
    _setBusy(pack, true);
    try {
      QuestionPack shared = await sharing.share(pack, uid: uid);
      _replace(shared);
      return wasShared
          ? 'Updated the shared copy of "${pack.title}".'
          : 'Shared "${pack.title}". Other players can now download it.';
    } on PackSharingException catch (e) {
      return e.message;
    } catch (e) {
      return 'Could not share the pack. Check your connection and try again.';
    } finally {
      _setBusy(pack, false);
    }
  }

  Future<String> unshare(QuestionPack pack) async {
    PackSharing? sharing = _sharing;
    String? uid = _uid;
    if (sharing == null || uid == null) {
      return loginToShare;
    }
    _setBusy(pack, true);
    try {
      QuestionPack local = await sharing.unshare(pack, uid: uid);
      _replace(local);
      return 'Stopped sharing "${pack.title}".';
    } on PackSharingException catch (e) {
      return e.message;
    } catch (e) {
      return 'Could not stop sharing. Check your connection and try again.';
    } finally {
      _setBusy(pack, false);
    }
  }

  Future<String> deletePack(QuestionPack pack) async {
    _setBusy(pack, true);
    try {
      if (pack.isShared && pack.canEdit) {
        PackSharing? sharing = _sharing;
        String? uid = _uid;
        if (sharing == null || uid == null) {
          return 'Log in as the author to delete a shared pack.';
        }
        try {
          await sharing.unshare(pack, uid: uid);
        } on PackSharingException catch (e) {
          return e.message;
        } catch (e) {
          return 'Could not remove the shared copy. '
              'Check your connection and try again.';
        }
      }
      await _repository.deletePack(pack.id);
      packs = packs.where((p) => p.id != pack.id).toList();
      return 'Deleted "${pack.title}".';
    } catch (e) {
      return 'Could not delete the pack.';
    } finally {
      _setBusy(pack, false);
    }
  }

  void _replace(QuestionPack pack) {
    packs = [for (QuestionPack p in packs) p.id == pack.id ? pack : p];
  }

  void _setBusy(QuestionPack pack, bool busy) {
    busyPackIds = Set.of(busyPackIds);
    if (busy) {
      busyPackIds.add(pack.id);
    } else {
      busyPackIds.remove(pack.id);
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
