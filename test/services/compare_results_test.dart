import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/score_calculator.dart';

// The ranking rule shared by pass-and-play and friend challenges:
// more points first, then the faster total time, tie only if both match.
void main() {
  group('ScoreCalculator.compareResults', () {
    test('more points sorts first', () {
      expect(ScoreCalculator.compareResults(500, 9000, 300, 1000), lessThan(0));
      expect(
        ScoreCalculator.compareResults(300, 1000, 500, 9000),
        greaterThan(0),
      );
    });

    test('same points: the faster time sorts first', () {
      expect(ScoreCalculator.compareResults(400, 2000, 400, 3000), lessThan(0));
      expect(
        ScoreCalculator.compareResults(400, 3000, 400, 2000),
        greaterThan(0),
      );
    });

    test('same points and time is 0 (a real tie)', () {
      expect(ScoreCalculator.compareResults(400, 2000, 400, 2000), 0);
      expect(ScoreCalculator.compareResults(0, 0, 0, 0), 0);
    });

    test('works as a sort comparator', () {
      List<List<int>> players = [
        [300, 5000],
        [500, 9000],
        [300, 4000],
        [0, 1000],
      ];
      players.sort((a, b) => ScoreCalculator.compareResults(a[0], a[1], b[0], b[1]));
      expect(players, [
        [500, 9000],
        [300, 4000],
        [300, 5000],
        [0, 1000],
      ]);
    });
  });
}
