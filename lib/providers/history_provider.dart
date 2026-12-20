import 'package:flutter/foundation.dart';

import '../models/game_result.dart';
import '../models/player_stats.dart';
import '../services/local_match_history.dart';
import '../services/result_service.dart';

/// The view-model for the History & Stats screen.
///
/// Firestore has the full history. Games saved on the phone that are not
/// uploaded yet are added to the list. Without internet the screen falls
/// back to every game stored on this phone.
class HistoryProvider extends ChangeNotifier {
  final String uid;
  final ResultService? _service;
  final LocalMatchHistory? _local;
  final bool isGuest;

  List<GameResult>? results;
  PlayerStats? stats;
  bool hasError = false;

  /// True when Firestore couldn't be reached and only the games on this
  /// phone are shown.
  bool isOffline = false;
  bool _disposed = false;

  HistoryProvider(
    this.uid, {
    ResultService? service,
    this._local,
    this.isGuest = false,
  }) : _service = isGuest ? null : service ?? ResultService() {
    load();
  }

  Future<void> load() async {
    hasError = false;
    isOffline = false;
    results = null;
    _update();

    List<GameResult> online = [];
    final service = _service;
    if (service != null) {
      try {
        online = await service.getMyResults(uid);
      } catch (e) {
        debugPrint('Could not load history from Firestore: $e');
        isOffline = true;
      }
    }

    List<GameResult> saved = [];
    LocalMatchHistory? local = _local;
    if (local != null) {
      try {
        saved = await local.matches(uid, onlyWaiting: !isGuest && !isOffline);
      } catch (e) {
        debugPrint('Could not read games saved on the phone: $e');
        hasError = isGuest;
      }
    }

    if (hasError || (isOffline && saved.isEmpty)) {
      hasError = true;
    } else {
      results = merge(online, saved);
      stats = PlayerStats(results!);
    }
    _update();
  }

  /// Firestore results plus the phone's games that Firestore doesn't have
  /// yet, newest first. A game without a date yet counts as newest.
  static List<GameResult> merge(
    List<GameResult> online,
    List<GameResult> saved,
  ) {
    Set<String> onlineIds = online.map((result) => result.id).toSet();
    List<GameResult> merged = [
      ...online,
      ...saved.where((result) => !onlineIds.contains(result.id)),
    ];
    DateTime now = DateTime.now();
    merged.sort((a, b) => (b.createdAt ?? now).compareTo(a.createdAt ?? now));
    return merged;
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
