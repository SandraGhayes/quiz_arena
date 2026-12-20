import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/solo_game_summary.dart';
import 'pending_score_store.dart';
import 'solo_result_saver.dart';

class OfflineFirstSoloResultSaver implements SoloResultSaver {
  final SoloResultSaver _online;
  final PendingScoreStore _store;
  final Duration uploadTimeout;
  final bool localOnly;
  final Future<void> Function()? _afterUpload;

  OfflineFirstSoloResultSaver({
    required this._online,
    required this._store,
    this.uploadTimeout = const Duration(seconds: 10),
    this.localOnly = false,
    this._afterUpload,
  });

  @override
  String newGameId() => _online.newGameId();

  @override
  Future<void> save(SoloGameSummary summary) async {
    await _store.add(summary);
    if (localOnly) return;
    try {
      await _online.save(summary).timeout(uploadTimeout);
      await _store.remove(summary.gameId);
    } catch (e) {
      debugPrint('Score kept on the phone, it will be uploaded later: $e');
      await _store.recordFailure(summary.gameId, e);
      return;
    }
    Future<void> Function()? afterUpload = _afterUpload;
    if (afterUpload != null) {
      unawaited(afterUpload());
    }
  }
}
