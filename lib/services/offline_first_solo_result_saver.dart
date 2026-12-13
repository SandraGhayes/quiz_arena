import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/solo_game_summary.dart';
import 'pending_score_store.dart';
import 'solo_result_saver.dart';

class OfflineFirstSoloResultSaver implements SoloResultSaver {
  final SoloResultSaver _online;
  final PendingScoreStore _store;
  final Duration uploadTimeout;
  final Future<void> Function()? _afterUpload;

  OfflineFirstSoloResultSaver({
    required SoloResultSaver online,
    required PendingScoreStore store,
    this.uploadTimeout = const Duration(seconds: 10),
    Future<void> Function()? afterUpload,
  }) : _online = online,
       _store = store,
       _afterUpload = afterUpload;

  @override
  String newGameId() => _online.newGameId();

  @override
  Future<void> save(SoloGameSummary summary) async {
    await _store.add(summary);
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
