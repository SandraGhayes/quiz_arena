import 'package:flutter/foundation.dart';

import '../models/question_pack.dart';
import '../services/pack_repository.dart';
import '../services/pack_sharing.dart';

class SharedPacksProvider extends ChangeNotifier {
  SharedPacksProvider(
    this._sharing,
    this._repository, {
    this._uid,
    this._ownerUid,
  });

  final PackSharing _sharing;
  final PackRepository _repository;
  final String? _uid;
  final String? _ownerUid;

  List<QuestionPack> packs = [];
  Set<String> downloadedIds = {};
  Set<String> busyPackIds = {};
  bool isLoading = false;
  String? error;
  bool _disposed = false;

  bool isDownloaded(QuestionPack pack) => downloadedIds.contains(pack.id);

  bool isBusy(QuestionPack pack) => busyPackIds.contains(pack.id);

  Future<void> load() async {
    isLoading = true;
    error = null;
    _notify();
    try {
      packs = await _sharing.browse(uid: _uid);
      List<QuestionPack> local = await _repository.listPacks(
        ownerUid: _ownerUid,
      );
      downloadedIds = {
        for (QuestionPack pack in local)
          if (pack.isDownloaded) pack.sharedId,
      };
    } catch (e) {
      error =
          'Could not load shared packs. Check your connection and try again.';
    }
    isLoading = false;
    _notify();
  }

  Future<String> download(QuestionPack pack) async {
    bool again = isDownloaded(pack);
    busyPackIds = {...busyPackIds, pack.id};
    _notify();
    try {
      await _sharing.download(pack, ownerUid: _ownerUid);
      downloadedIds = {...downloadedIds, pack.id};
      return again
          ? 'Updated "${pack.title}" on this phone.'
          : 'Downloaded "${pack.title}". You can find it in your question packs.';
    } on StateError catch (e) {
      return e.message;
    } on PackValidationException {
      return 'This pack is not valid and cannot be downloaded.';
    } catch (e) {
      return 'Could not download the pack. Please try again.';
    } finally {
      busyPackIds = {...busyPackIds}..remove(pack.id);
      _notify();
    }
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
