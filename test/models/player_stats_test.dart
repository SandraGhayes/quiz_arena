import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/game_result.dart';
import 'package:quiz_arena/models/leaderboard.dart';
import 'package:quiz_arena/models/player_stats.dart';

GameResult _game({
  String id = 'g',
  String mode = GameResult.solo,
  String? category = 'Science',
  int points = 100,
  int correct = 1,
  int total = 2,
  int bestStreak = 1,
  String? outcome,
}) {
  return GameResult(
    id: id,
    mode: mode,
    category: category,
    difficulty: 'easy',
    points: points,
    correct: correct,
    totalQuestions: total,
    timeMs: 1000,
    bestStreak: bestStreak,
    outcome: outcome,
    opponentNickname: null,
    createdAt: null,
  );
}

void main() {
  group('PlayerStats', () {
    test('no games gives zeros, not a division by zero', () {
      PlayerStats stats = PlayerStats([]);

      expect(stats.gamesPlayed, 0);
      expect(stats.accuracy, 0);
      expect(stats.wrong, 0);
      expect(stats.recentAccuracy, isEmpty);
      expect(stats.categoriesByAccuracy, isEmpty);
    });

    test('adds up games, answers, points and the best streak', () {
      PlayerStats stats = PlayerStats([
        _game(points: 300, correct: 3, total: 5, bestStreak: 2),
        _game(points: 500, correct: 4, total: 5, bestStreak: 4),
        _game(points: 0, correct: 0, total: 5, bestStreak: 0),
      ]);

      expect(stats.gamesPlayed, 3);
      expect(stats.correct, 7);
      expect(stats.questions, 15);
      expect(stats.wrong, 8);
      expect(stats.accuracy, closeTo(7 / 15, 0.0001));
      expect(stats.totalPoints, 800);
      expect(stats.bestStreak, 4);
    });

    test('counts challenge wins, losses and ties only', () {
      PlayerStats stats = PlayerStats([
        _game(mode: GameResult.challenge, outcome: GameResult.win),
        _game(mode: GameResult.challenge, outcome: GameResult.win),
        _game(mode: GameResult.challenge, outcome: GameResult.loss),
        _game(mode: GameResult.challenge, outcome: GameResult.tie),
        _game(mode: GameResult.challenge, outcome: GameResult.declined),
        _game(mode: GameResult.challenge, outcome: null),
        _game(),
      ]);

      expect(stats.gamesPlayed, 7);
      expect(stats.wins, 2);
      expect(stats.losses, 1);
      expect(stats.ties, 1);
    });

    test('groups by category, a missing category counts as Mixed', () {
      PlayerStats stats = PlayerStats([
        _game(category: 'Science', correct: 1, total: 4),
        _game(category: 'Science', correct: 3, total: 4),
        _game(category: 'History', correct: 5, total: 5),
        _game(category: null, correct: 0, total: 5),
      ]);

      expect(stats.categories.keys, containsAll(['Science', 'History', 'Mixed']));
      expect(stats.categories['Science']!.games, 2);
      expect(stats.categories['Science']!.correct, 4);
      expect(stats.categories['Science']!.questions, 8);
      expect(stats.categories['Science']!.accuracy, 0.5);
      expect(stats.categories['Mixed']!.accuracy, 0);
    });

    test('categoriesByAccuracy: best first, equal accuracy by name', () {
      PlayerStats stats = PlayerStats([
        _game(category: 'Science', correct: 1, total: 2),
        _game(category: 'Art', correct: 1, total: 2),
        _game(category: 'History', correct: 2, total: 2),
        _game(category: 'Math', correct: 0, total: 2),
      ]);

      expect(stats.categoriesByAccuracy, ['History', 'Art', 'Science', 'Math']);
    });

    test('recentAccuracy has the last 10 games, oldest first', () {
      // The history list is newest first: game 0 is the newest.
      List<GameResult> results = [
        for (int i = 0; i < 12; i++) _game(id: 'g$i', correct: i % 3, total: 2),
      ];

      PlayerStats stats = PlayerStats(results);

      expect(stats.recentAccuracy, hasLength(PlayerStats.recentGameCount));
      // Last item = newest game (g0: 0/2), first item = 10th newest (g9: 0/2).
      expect(stats.recentAccuracy.last, 0);
      expect(stats.recentAccuracy[8], 0.5); // g1: 1/2
      expect(stats.recentAccuracy[7], 1.0); // g2: 2/2
      expect(stats.recentAccuracy.first, 0); // g9: 0/2
    });

    test('a game with 0 questions has 0 accuracy in the chart', () {
      PlayerStats stats = PlayerStats([_game(correct: 0, total: 0)]);
      expect(stats.recentAccuracy, [0]);
    });
  });

  group('Leaderboard.sharedRanks', () {
    test('equal points share a rank and the next rank is skipped', () {
      expect(Leaderboard.sharedRanks([100, 90, 90, 80]), [1, 2, 2, 4]);
    });

    test('everyone tied is rank 1', () {
      expect(Leaderboard.sharedRanks([50, 50, 50]), [1, 1, 1]);
    });

    test('different points give 1, 2, 3', () {
      expect(Leaderboard.sharedRanks([30, 20, 10]), [1, 2, 3]);
    });

    test('empty list', () {
      expect(Leaderboard.sharedRanks([]), isEmpty);
    });
  });
}
