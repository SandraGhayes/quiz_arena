import 'package:flutter/foundation.dart';

import '../models/leaderboard.dart';
import '../services/leaderboard_service.dart';

/// The view-model for the Leaderboards screen (all time and this week).
class LeaderboardProvider extends ChangeNotifier {
  final String uid;
  final LeaderboardService _service;

  Leaderboard? global;
  Leaderboard? weekly;
  bool isLoading = false;
  bool hasError = false;
  bool _disposed = false;

  LeaderboardProvider(this.uid, {LeaderboardService? service})
      : _service = service ?? LeaderboardService() {
    load();
  }

  String get weekKey => LeaderboardService.currentWeekKey();

  Future<void> load() async {
    isLoading = true;
    hasError = false;
    _update();
    try {
      global = await _service.getGlobal(uid);
      weekly = await _service.getWeekly(uid);
    } catch (e) {
      hasError = true;
    }
    isLoading = false;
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
