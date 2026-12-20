import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/challenge.dart';
import 'package:quiz_arena/models/challenge_attempt.dart';
import 'package:quiz_arena/models/player.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/services/challenge_attempt_store.dart';
import 'package:quiz_arena/services/challenge_service.dart';
import 'package:quiz_arena/services/question_source.dart';
import 'package:quiz_arena/services/user_service.dart';

/// Test helpers shared by the Member 3 tests (pass-and-play, friend
/// challenges, leaderboards and history). Nothing here talks to Firebase
/// or the internet.

/// Question number [i]. The right answer is always "right i", so a test
/// can pick the correct or a wrong answer without looking at the shuffle.
Question makeQuestion(int i, {String category = 'Science'}) {
  return Question(
    text: 'Question $i',
    category: category,
    difficulty: 'easy',
    correctAnswer: 'right $i',
    incorrectAnswers: ['wrong $i a', 'wrong $i b', 'wrong $i c'],
  );
}

List<Question> makeQuestions(int count) {
  return [for (int i = 1; i <= count; i++) makeQuestion(i)];
}

/// The right answer for question number [i] (see [makeQuestion]).
String rightAnswer(int i) => 'right $i';

/// A wrong answer for question number [i].
String wrongAnswer(int i) => 'wrong $i a';

/// A QuestionSource that returns [makeQuestions] instantly, or fails.
class FakeQuestionSource implements QuestionSource {
  bool fail = false;
  bool empty = false;
  int calls = 0;
  int? lastAmount;
  String? lastCategory;
  String? lastDifficulty;

  @override
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  }) async {
    calls++;
    lastAmount = amount;
    lastCategory = category;
    lastDifficulty = difficulty;
    if (fail) {
      throw Exception('no internet');
    }
    if (empty) {
      return [];
    }
    return makeQuestions(amount);
  }
}

/// One call to ChallengeService.submitScore.
class SubmittedScore {
  final String challengeId;
  final String uid;
  final int points;
  final int correct;
  final int timeMs;
  final int bestStreak;

  SubmittedScore(
    this.challengeId,
    this.uid,
    this.points,
    this.correct,
    this.timeMs,
    this.bestStreak,
  );
}

/// A ChallengeService that records calls instead of writing to Firestore.
/// Set [submitError] to make the upload fail (for example no internet).
class FakeChallengeService extends ChallengeService {
  final StreamController<List<Challenge>> challenges =
      StreamController<List<Challenge>>.broadcast();
  final List<SubmittedScore> submitted = [];
  final List<String> started = [];
  final List<String> accepted = [];
  final List<String> declined = [];
  Object? submitError;

  /// When set, submitScore waits for it, so a test can look at the
  /// "submitting" state.
  Completer<void>? submitGate;

  FakeChallengeService() : super(db: FakeFirebaseFirestore());

  /// Challenges sent with createChallenge, as (from, to, questions).
  final List<(UserProfile, UserProfile, List<Question>)> created = [];

  @override
  Future<String> createChallenge({
    required UserProfile from,
    required UserProfile to,
    required String? category,
    required String? difficulty,
    required List<Question> questions,
  }) async {
    created.add((from, to, questions));
    return 'new-challenge';
  }

  @override
  Stream<List<Challenge>> watchMyChallenges(String uid) => challenges.stream;

  @override
  Future<void> markStarted(String challengeId, String uid) async {
    started.add(challengeId);
  }

  @override
  Future<void> accept(String challengeId, String uid) async {
    accepted.add(challengeId);
  }

  @override
  Future<void> decline(String challengeId, String uid) async {
    declined.add(challengeId);
  }

  @override
  Future<void> submitScore({
    required String challengeId,
    required String uid,
    required int points,
    required int correct,
    required int timeMs,
    required int bestStreak,
  }) async {
    Completer<void>? gate = submitGate;
    if (gate != null) {
      await gate.future;
    }
    Object? error = submitError;
    if (error != null) {
      throw error;
    }
    submitted.add(
      SubmittedScore(challengeId, uid, points, correct, timeMs, bestStreak),
    );
  }
}

/// One saved attempt in [MemoryAttemptStore].
class SavedAttempt {
  final ChallengeAttempt attempt;
  final List<PlayerAnswer> answers;

  SavedAttempt(this.attempt, this.answers);
}

/// ChallengeAttemptStore kept in a map instead of SQLite, for view-model
/// tests that run inside fakeAsync.
class MemoryAttemptStore extends ChallengeAttemptStore {
  /// Attempts not uploaded yet, by match id.
  final Map<String, SavedAttempt> waiting = {};
  int saveCount = 0;
  final List<String> removed = [];

  MemoryAttemptStore() : super(() => throw UnimplementedError());

  @override
  Future<void> save(
    ChallengeAttempt attempt,
    List<Question> questions,
    List<PlayerAnswer> answers,
  ) async {
    saveCount++;
    waiting[attempt.matchId] = SavedAttempt(attempt, List.of(answers));
  }

  @override
  Future<List<ChallengeAttempt>> pending(String uid) async {
    return waiting.values
        .map((saved) => saved.attempt)
        .where((attempt) => attempt.uid == uid)
        .toList();
  }

  @override
  Future<void> remove(String challengeId, String uid) async {
    removed.add(challengeId);
    waiting.remove(ChallengeAttempt.matchIdFor(challengeId, uid));
  }
}

/// UserService with players kept in a map (no Firebase).
class FakeUserService extends UserService {
  final Map<String, UserProfile> users = {};

  void addUser(String uid, String nickname) {
    users[uid] = UserProfile(
      uid: uid,
      nickname: nickname,
      nicknameLower: nickname.toLowerCase(),
    );
  }

  @override
  Future<UserProfile?> getUser(
    String uid, {
    bool includeIncomplete = false,
  }) async {
    return users[uid];
  }

  @override
  Future<UserProfile?> findByNickname(String nickname) async {
    for (UserProfile user in users.values) {
      if (user.nicknameLower == nickname.trim().toLowerCase()) {
        return user;
      }
    }
    return null;
  }
}

/// A signed-in Firebase user for widget tests.
class FakeUser extends Fake implements User {
  @override
  final String uid;

  @override
  final bool isAnonymous;

  FakeUser({this.uid = 'alice', this.isAnonymous = false});
}

/// A challenge between alice (sender) and bob (receiver).
Challenge makeChallenge({
  String id = 'c1',
  String status = Challenge.pending,
  Map<String, ChallengeScore> scores = const {},
  String? winnerUid,
  List<String> startedBy = const [],
  int questionCount = 3,
  DateTime? createdAt,
}) {
  return Challenge(
    id: id,
    fromUid: 'alice',
    fromNickname: 'Alice',
    toUid: 'bob',
    toNickname: 'Bob',
    status: status,
    category: 'Science',
    difficulty: 'easy',
    questions: makeQuestions(questionCount),
    scores: scores,
    winnerUid: winnerUid,
    createdAt: createdAt ?? DateTime(2026, 12, 1),
    startedBy: startedBy,
  );
}

ChallengeScore score(int points, {int correct = 0, int timeMs = 10000}) {
  return ChallengeScore(points: points, correct: correct, timeMs: timeMs);
}
