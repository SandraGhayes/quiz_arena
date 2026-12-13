import 'dart:async';

import 'package:quiz_arena/models/solo_game_summary.dart';
import 'package:quiz_arena/services/solo_result_saver.dart';

class FakeSoloResultSaver implements SoloResultSaver {
  bool offline = false;
  bool neverAnswers = false;
  int attempts = 0;
  final List<SoloGameSummary> uploaded = [];

  @override
  String newGameId() => 'game-from-firestore';

  @override
  Future<void> save(SoloGameSummary summary) async {
    attempts++;
    if (neverAnswers) {
      await Completer<void>().future;
    }
    if (offline) {
      throw Exception('No internet connection');
    }
    uploaded.add(summary);
  }
}

SoloGameSummary makeSummary(String gameId, {String uid = 'user-1'}) {
  return SoloGameSummary(
    gameId: gameId,
    uid: uid,
    category: 'Science',
    difficulty: 'easy',
    points: 420,
    correct: 4,
    totalQuestions: 5,
    timeMs: 31000,
    bestStreak: 3,
  );
}
