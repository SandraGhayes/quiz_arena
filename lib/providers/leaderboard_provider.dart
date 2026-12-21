import 'package:flutter/foundation.dart';

import '../models/leaderboard.dart';
import '../services/leaderboard_service.dart';
import '../services/local_match_history.dart';

/// The view-model for the Leaderboards screen (all time and this week).
class LeaderboardProvider extends ChangeNotifier {
  final String uid;
  final LeaderboardService _service;
  final bool isGuest;
  final LocalMatchHistory? _local;
  final Listenable? _reloadOn;

  Leaderboard? global;
  Leaderboard? weekly;
  int? guestTotalPoints;
  int? guestWeeklyPoints;
  bool isLoading = false;
  bool hasError = false;
  bool _disposed = false;

  LeaderboardProvider(
    this.uid, {
    LeaderboardService? service,
    this.isGuest = false,
    this._local,
    this._reloadOn,
  }) : _service = service ?? LeaderboardService() {
    _reloadOn?.addListener(load);
    load();
  }

  String get weekKey => LeaderboardService.currentWeekKey();

  Future<void> load() async {
    if (isLoading) return;
    isLoading = true;
    hasError = false;
    _update();
    if (isGuest) {
      try {
        final games = await _local?.matches(uid) ?? [];
        int totalPoints = 0;
        int weeklyBest = 0;
        final currentWeek = weekKey;
        for (final game in games) {
          totalPoints += game.points;
          final date = game.createdAt;
          if (date != null &&
              LeaderboardService.weekKey(date) == currentWeek &&
              game.points > weeklyBest) {
            weeklyBest = game.points;
          }
        }
        guestTotalPoints = totalPoints;
        guestWeeklyPoints = weeklyBest;
      } catch (e) {
        guestTotalPoints = null;
        guestWeeklyPoints = null;
        debugPrint('Could not read guest points: $e');
      }
      _update();
    }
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
    _reloadOn?.removeListener(load);
    super.dispose();
  }
}
