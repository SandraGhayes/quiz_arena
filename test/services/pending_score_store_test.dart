import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/player.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/models/solo_game_summary.dart';
import 'package:quiz_arena/services/pending_score_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fake_solo_result_saver.dart';
import '../helpers/test_database.dart';

void main() {
  late Database db;
  late PendingScoreStore store;

  setUp(() async {
    db = await openTestDatabase();
    store = PendingScoreStore(() async => db);
  });

  tearDown(() async {
    await db.close();
  });

  test('saves the game, its player and a pending upload', () async {
    await store.add(makeSummary('g1'));

    expect(await db.query('players'), hasLength(1));
    List<Map<String, Object?>> matches = await db.query('matches');
    expect(matches.single['id'], 'g1');
    expect(matches.single['mode'], 'solo');
    expect(matches.single['points'], 420);
    expect(await store.count(), 1);
  });

  test('saves every answer of the game in match_answers', () async {
    List<Question> questions = [
      Question(
        text: 'Capital of Egypt?',
        category: 'Geography',
        difficulty: 'easy',
        correctAnswer: 'Cairo',
        incorrectAnswers: ['Giza', 'Luxor', 'Aswan'],
      ),
      Question(
        text: '5 x 5?',
        category: 'Math',
        difficulty: 'easy',
        correctAnswer: '25',
        incorrectAnswers: ['20', '10', '55'],
      ),
    ];
    List<PlayerAnswer> answers = [
      PlayerAnswer(answer: 'Cairo', isCorrect: true, points: 150, timeMs: 5000),
      PlayerAnswer(answer: '20', isCorrect: false, points: 0, timeMs: 7000),
    ];

    await store.add(
      SoloGameSummary(
        gameId: 'g1',
        uid: 'user-1',
        category: null,
        difficulty: 'easy',
        points: 150,
        correct: 1,
        totalQuestions: 2,
        timeMs: 12000,
        bestStreak: 1,
        questions: questions,
        answers: answers,
      ),
    );

    List<Map<String, Object?>> rows = await db.query(
      'match_answers',
      orderBy: 'question_index',
    );
    expect(rows, hasLength(2));
    expect(rows[1]['match_id'], 'g1');
    expect(rows[1]['question_text'], '5 x 5?');
    expect(rows[1]['chosen_answer'], '20');
    expect(rows[1]['correct_answer'], '25');
    expect(rows[1]['is_correct'], 0);
    expect(rows[1]['time_ms'], 7000);
    expect(rows[0]['is_correct'], 1);
    expect(rows[0]['points'], 150);
  });

  test('a timed-out answer is saved with no chosen answer', () async {
    await store.add(
      SoloGameSummary(
        gameId: 'g1',
        uid: 'user-1',
        category: null,
        difficulty: null,
        points: 0,
        correct: 0,
        totalQuestions: 1,
        timeMs: 20000,
        bestStreak: 0,
        questions: [
          Question(
            text: '10 + 5?',
            category: 'Math',
            difficulty: 'easy',
            correctAnswer: '15',
            incorrectAnswers: ['14', '16', '50'],
          ),
        ],
        answers: [
          PlayerAnswer(
            answer: null,
            isCorrect: false,
            points: 0,
            timeMs: 20000,
          ),
        ],
      ),
    );

    Map<String, Object?> row = (await db.query('match_answers')).single;
    expect(row['chosen_answer'], isNull);
    expect(row['is_correct'], 0);
  });

  test('queues the same game only once', () async {
    await store.add(makeSummary('g1'));
    await store.add(makeSummary('g1'));

    expect(await store.count(), 1);
    expect(await db.query('matches'), hasLength(1));
  });

  test('returns pending games with all their fields, oldest first', () async {
    await store.add(makeSummary('g1'));
    await store.add(makeSummary('g2', uid: 'user-2'));

    List<SoloGameSummary> pending = await store.pending();

    expect(pending.map((s) => s.gameId), ['g1', 'g2']);
    expect(pending[1].uid, 'user-2');
    expect(pending[0].category, 'Science');
    expect(pending[0].difficulty, 'easy');
    expect(pending[0].correct, 4);
    expect(pending[0].totalQuestions, 5);
    expect(pending[0].timeMs, 31000);
    expect(pending[0].bestStreak, 3);
  });

  test('removing an upload keeps the game in history', () async {
    await store.add(makeSummary('g1'));

    await store.remove('g1');

    expect(await store.count(), 0);
    expect(await db.query('matches'), hasLength(1));
  });

  test('records failed attempts and the last error', () async {
    await store.add(makeSummary('g1'));

    await store.recordFailure('g1', Exception('timeout'));
    await store.recordFailure('g1', Exception('offline'));

    Map<String, Object?> row = (await db.query('pending_scores')).single;
    expect(row['attempts'], 2);
    expect(row['last_error'], contains('offline'));
  });
}
