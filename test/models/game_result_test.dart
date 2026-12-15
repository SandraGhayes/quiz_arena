import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/game_result.dart';

GameResult _result({
  String mode = GameResult.challenge,
  String? outcome,
  bool waitingToUpload = false,
}) {
  return GameResult(
    id: 'r1',
    mode: mode,
    category: null,
    difficulty: null,
    points: 0,
    correct: 0,
    totalQuestions: 0,
    timeMs: 0,
    bestStreak: 0,
    outcome: outcome,
    opponentNickname: null,
    createdAt: null,
    waitingToUpload: waitingToUpload,
  );
}

void main() {
  group('GameResult.fromMap', () {
    test('reads a challenge result document', () {
      GameResult result = GameResult.fromMap('c1_alice', {
        'uid': 'alice',
        'mode': 'challenge',
        'category': 'History',
        'difficulty': 'medium',
        'points': 640,
        'correct': 5,
        'totalQuestions': 6,
        'timeMs': 41000,
        'bestStreak': 4,
        'outcome': 'win',
        'opponentNickname': 'Bob',
        'createdAt': Timestamp.fromDate(DateTime(2026, 12, 3, 18)),
      });

      expect(result.id, 'c1_alice');
      expect(result.isChallenge, isTrue);
      expect(result.category, 'History');
      expect(result.difficulty, 'medium');
      expect(result.points, 640);
      expect(result.correct, 5);
      expect(result.totalQuestions, 6);
      expect(result.timeMs, 41000);
      expect(result.bestStreak, 4);
      expect(result.outcome, GameResult.win);
      expect(result.opponentNickname, 'Bob');
      expect(result.createdAt, DateTime(2026, 12, 3, 18));
      expect(result.waitingToUpload, isFalse);
    });

    test('an empty document is a solo game with zeros', () {
      GameResult result = GameResult.fromMap('x', {});

      expect(result.mode, GameResult.solo);
      expect(result.isChallenge, isFalse);
      expect(result.points, 0);
      expect(result.totalQuestions, 0);
      expect(result.outcome, isNull);
      expect(result.createdAt, isNull);
    });
  });

  group('resultText', () {
    test('solo game', () {
      expect(_result(mode: GameResult.solo).resultText, 'Solo game');
    });

    test('challenge outcomes', () {
      expect(_result(outcome: GameResult.win).resultText, 'Won');
      expect(_result(outcome: GameResult.loss).resultText, 'Lost');
      expect(_result(outcome: GameResult.tie).resultText, 'Tie');
      expect(
        _result(outcome: GameResult.declined).resultText,
        'Declined by opponent',
      );
      expect(_result(outcome: null).resultText, 'Waiting for opponent');
    });

    test('games still on the phone say they are waiting to upload', () {
      expect(
        _result(waitingToUpload: true).resultText,
        'Challenge, waiting to upload',
      );
      expect(
        _result(mode: GameResult.solo, waitingToUpload: true).resultText,
        'Waiting to upload',
      );
    });
  });
}
