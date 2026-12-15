import 'package:flutter/foundation.dart';

import '../models/game_result.dart';
import '../models/player_stats.dart';
import '../services/result_service.dart';

class HistoryProvider extends ChangeNotifier {
  final String uid;
  final ResultService _service;

  List<GameResult>? results;
  PlayerStats? stats;
  bool hasError = false;
  bool _disposed = false;

  HistoryProvider(this.uid, {ResultService? service})
      : _service = service ?? ResultService() {
    load();
  }

  Future<void> load() async {
    hasError = false;
    results = null;
    _update();
    try {
      results = await _service.getMyResults(uid);
      stats = PlayerStats(results!);
    } catch (e) {
      hasError = true;
    }
    _update();
  }

  void _update() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
