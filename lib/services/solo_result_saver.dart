import '../models/solo_game_summary.dart';
import 'result_service.dart';

/// Where SoloGame saves its result. The app uses Firestore; tests pass a
/// fake, so SoloGame never needs Firebase in tests.
abstract class SoloResultSaver {
  String newGameId();

  Future<void> save(SoloGameSummary summary);
}

/// Saves through ResultService, so the points reach the leaderboards and
/// the game shows up in history.
class FirestoreSoloResultSaver implements SoloResultSaver {
  FirestoreSoloResultSaver([ResultService? service])
    : _service = service ?? ResultService();

  final ResultService _service;

  @override
  String newGameId() => _service.newGameId();

  @override
  Future<void> save(SoloGameSummary summary) {
    return _service.saveSoloResult(
      gameId: summary.gameId,
      uid: summary.uid,
      category: summary.category,
      difficulty: summary.difficulty,
      points: summary.points,
      correct: summary.correct,
      totalQuestions: summary.totalQuestions,
      timeMs: summary.timeMs,
      bestStreak: summary.bestStreak,
      playedAt: summary.playedAt,
    );
  }
}
