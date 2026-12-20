import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../models/solo_game_summary.dart';
import 'pending_score_store.dart';
import 'solo_result_saver.dart';

class ScoreSync {
  final PendingScoreStore _store;
  final SoloResultSaver Function() _createUploader;
  final Duration uploadTimeout;
  final bool Function(String uid)? canUpload;

  SoloResultSaver? _uploader;
  Future<int>? _running;
  bool _runAgain = false;
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  ScoreSync({
    required this._store,
    required this._createUploader,
    this.uploadTimeout = const Duration(seconds: 10),
    this.canUpload,
  });

  void start(Stream<List<ConnectivityResult>> connectivityChanges) {
    if (_subscription != null) {
      return;
    }
    _subscription = connectivityChanges.where(hasConnection).listen((_) {
      syncNow();
    });
    syncNow();
  }

  static bool hasConnection(List<ConnectivityResult> results) {
    return results.any((result) => result != ConnectivityResult.none);
  }

  Future<int> syncNow() {
    Future<int>? running = _running;
    if (running != null) {
      _runAgain = true;
      return running;
    }
    return _running = _syncUntilDone();
  }

  Future<int> _syncUntilDone() async {
    int total = 0;
    do {
      _runAgain = false;
      total += await _uploadPending();
    } while (_runAgain);
    _running = null;
    return total;
  }

  Future<int> _uploadPending() async {
    List<SoloGameSummary> pending;
    try {
      pending = await _store.pending();
    } catch (e) {
      debugPrint('Could not read the saved scores: $e');
      return 0;
    }

    int uploaded = 0;
    for (SoloGameSummary summary in pending) {
      try {
        if (canUpload?.call(summary.uid) == false) continue;
        SoloResultSaver uploader = _uploader ??= _createUploader();
        await uploader.save(summary).timeout(uploadTimeout);
        await _store.remove(summary.gameId);
        uploaded++;
      } catch (e) {
        debugPrint('Could not upload score ${summary.gameId}: $e');
        try {
          await _store.recordFailure(summary.gameId, e);
        } catch (_) {}
      }
    }

    if (uploaded > 0) {
      debugPrint('Uploaded $uploaded saved score(s)');
    }
    return uploaded;
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
  }
}
