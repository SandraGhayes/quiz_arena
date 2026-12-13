import 'package:flutter/foundation.dart';

import '../models/question_pack.dart';
import '../services/pack_repository.dart';

class PackListProvider extends ChangeNotifier {
  PackListProvider(this._repository);

  final PackRepository _repository;

  List<QuestionPack> packs = [];
  bool isLoading = false;
  String? error;
  bool _disposed = false;

  Future<void> load() async {
    isLoading = true;
    error = null;
    _notify();
    try {
      packs = await _repository.listPacks();
    } catch (e) {
      error = 'Could not load your question packs.';
    }
    isLoading = false;
    _notify();
  }

  Future<bool> deletePack(String id) async {
    try {
      await _repository.deletePack(id);
    } catch (e) {
      error = 'Could not delete the pack.';
      _notify();
      return false;
    }
    packs = packs.where((pack) => pack.id != id).toList();
    _notify();
    return true;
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
