import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../models/challenge.dart';
import '../models/challenge_attempt.dart';
import '../models/question.dart';
import '../services/challenge_attempt_store.dart';
import '../services/challenge_service.dart';
import '../services/question_source.dart';
import '../services/score_sync.dart';
import '../services/user_service.dart';
import 'challenge_game.dart';

/// Which challenges the list shows.
enum ChallengeFilter { all, sent, received }

/// The view-model behind every challenge screen. Created in main.dart once
/// the player is logged in.
///
/// It listens to the player's challenges in Firestore, and it uploads
/// challenge scores that were saved on the phone while offline as soon as
/// the connection comes back.
class ChallengesProvider extends ChangeNotifier {
  final String uid;
  final QuestionSource questionSource;
  final ChallengeService _challengeService;
  final UserService _userService;
  final ChallengeAttemptStore? _attemptStore;
  late final StreamSubscription<List<Challenge>> _subscription;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  List<Challenge>? challenges;
  bool hasError = false;
  ChallengeFilter filter = ChallengeFilter.all;

  /// Challenges this player has a saved attempt for that is not uploaded
  /// yet. They can't be played again.
  Set<String> pendingIds = {};

  String? _activeChallengeId;
  bool _syncing = false;
  bool _disposed = false;

  ChallengesProvider({
    required this.uid,
    required this.questionSource,
    ChallengeService? challengeService,
    UserService? userService,
    ChallengeAttemptStore? attemptStore,
    Stream<List<ConnectivityResult>>? connectivityChanges,
  })  : _challengeService = challengeService ?? ChallengeService(),
        _userService = userService ?? UserService(),
        _attemptStore = attemptStore {
    _subscription = _challengeService.watchMyChallenges(uid).listen(
      (list) {
        challenges = list;
        hasError = false;
        _forgetUploadedAttempts(list);
        _update();
      },
      onError: (Object error) {
        hasError = true;
        _update();
      },
    );

    if (attemptStore != null) {
      Stream<List<ConnectivityResult>> changes =
          connectivityChanges ?? Connectivity().onConnectivityChanged;
      _connectivitySubscription =
          changes.where(ScoreSync.hasConnection).listen((_) => syncPending());
      _refreshPending().then((_) => syncPending());
    }
  }

  bool canRespond(Challenge challenge) => challenge.canRespond(uid);

  bool hasPendingAttempt(Challenge challenge) =>
      pendingIds.contains(challenge.id);

  /// Like Challenge.canPlay, but also false when an attempt is already
  /// saved on this phone.
  bool canPlay(Challenge challenge) {
    return challenge.canPlay(uid) && !hasPendingAttempt(challenge);
  }

  /// The player started this challenge somewhere but no score arrived and
  /// none is saved on this phone, so they must send a 0-point forfeit.
  bool mustForfeit(Challenge challenge) {
    return challenge.leftUnfinished(uid) &&
        !hasPendingAttempt(challenge) &&
        challenge.id != _activeChallengeId;
  }

  /// Sends a score of 0 with every question counted as timed out.
  Future<void> sendForfeit(Challenge challenge) async {
    if (!mustForfeit(challenge)) {
      return;
    }
    await _challengeService.submitScore(
      challengeId: challenge.id,
      uid: uid,
      points: 0,
      correct: 0,
      timeMs: challenge.questions.length * ChallengeGame.timeLimitSeconds * 1000,
      bestStreak: 0,
    );
  }

  String statusText(Challenge challenge) {
    if (!challenge.isCompleted &&
        !challenge.isDeclined &&
        hasPendingAttempt(challenge)) {
      return 'Score saved, it will be sent when you are online';
    }
    return challenge.statusText(uid);
  }

  void setFilter(ChallengeFilter newFilter) {
    filter = newFilter;
    _update();
  }

  /// The challenges that match the sent / received filter.
  List<Challenge> get _shown {
    List<Challenge> all = challenges ?? [];
    if (filter == ChallengeFilter.sent) {
      return all.where((challenge) => challenge.isSentBy(uid)).toList();
    }
    if (filter == ChallengeFilter.received) {
      return all.where((challenge) => !challenge.isSentBy(uid)).toList();
    }
    return all;
  }

  List<Challenge> get yourTurn {
    return _shown
        .where((challenge) =>
            !challenge.isCompleted &&
            !challenge.isDeclined &&
            (canRespond(challenge) ||
                canPlay(challenge) ||
                mustForfeit(challenge)))
        .toList();
  }

  List<Challenge> get waiting {
    return _shown
        .where((challenge) =>
            !challenge.isCompleted &&
            !challenge.isDeclined &&
            !canRespond(challenge) &&
            !canPlay(challenge) &&
            !mustForfeit(challenge))
        .toList();
  }

  List<Challenge> get finished {
    return _shown
        .where((challenge) => challenge.isCompleted || challenge.isDeclined)
        .toList();
  }

  Challenge? findChallenge(String challengeId) {
    for (Challenge challenge in challenges ?? []) {
      if (challenge.id == challengeId) {
        return challenge;
      }
    }
    return null;
  }

  Future<void> accept(String challengeId) {
    return _challengeService.accept(challengeId, uid);
  }

  Future<void> decline(String challengeId) {
    return _challengeService.decline(challengeId, uid);
  }

  Future<String> sendChallenge({
    required String nickname,
    required String? category,
    required String? difficulty,
    required int questionCount,
  }) async {
    UserProfile? me = await _userService.getUser(uid);
    if (me == null) {
      throw ChallengeException(
          'Your profile was not found. Try logging in again.');
    }
    UserProfile? friend = await _userService.findByNickname(nickname);
    if (friend == null) {
      throw ChallengeException('No player is called "$nickname".');
    }
    if (friend.uid == me.uid) {
      throw ChallengeException("You can't challenge yourself.");
    }

    List<Question> questions = await questionSource.getQuestions(
      amount: questionCount,
      category: category,
      difficulty: difficulty,
    );
    if (questions.isEmpty) {
      throw ChallengeException(
          'No questions match these settings. Try other ones.');
    }

    return _challengeService.createChallenge(
      from: me,
      to: friend,
      category: category,
      difficulty: difficulty,
      questions: questions,
    );
  }

  ChallengeGame createGame(Challenge challenge) {
    _activeChallengeId = challenge.id;
    return ChallengeGame(
      challenge: challenge,
      uid: uid,
      nickname: challenge.nicknameOf(uid),
      challengeService: _challengeService,
      attemptStore: _attemptStore,
      onFinished: _refreshPending,
      onClosed: () {
        if (_activeChallengeId == challenge.id) {
          _activeChallengeId = null;
        }
        _refreshPending().then((_) => syncPending());
      },
    );
  }

  /// Uploads every saved attempt that hasn't reached Firestore yet. The
  /// challenge being played right now is skipped; its game uploads it.
  /// Uploading twice is safe: submitScore ignores a second score.
  Future<void> syncPending() async {
    ChallengeAttemptStore? store = _attemptStore;
    if (store == null || _syncing || _disposed) {
      return;
    }
    _syncing = true;
    try {
      List<ChallengeAttempt> attempts = await store.pending(uid);
      for (ChallengeAttempt attempt in attempts) {
        if (attempt.challengeId == _activeChallengeId) {
          continue;
        }
        if (await _upload(attempt)) {
          await store.remove(attempt.challengeId, uid);
        }
      }
    } catch (e) {
      debugPrint('Could not upload saved challenge scores: $e');
    }
    _syncing = false;
    await _refreshPending();
  }

  /// True when the attempt no longer needs to be kept: it was uploaded,
  /// or Firestore will never take it (declined or deleted challenge).
  Future<bool> _upload(ChallengeAttempt attempt) async {
    try {
      await _challengeService
          .submitScore(
            challengeId: attempt.challengeId,
            uid: uid,
            points: attempt.points,
            correct: attempt.correct,
            timeMs: attempt.timeMs,
            bestStreak: attempt.bestStreak,
          )
          .timeout(ChallengeGame.uploadTimeout);
      return true;
    } on ChallengeException {
      return true;
    } catch (e) {
      debugPrint('Challenge ${attempt.challengeId} not sent yet: $e');
      return false;
    }
  }

  Future<void> _refreshPending() async {
    ChallengeAttemptStore? store = _attemptStore;
    if (store == null || _disposed) {
      return;
    }
    try {
      pendingIds = await store.pendingChallengeIds(uid);
    } catch (e) {
      debugPrint('Could not read saved challenge scores: $e');
    }
    _update();
  }

  /// If Firestore already has this player's score, the copy on the phone
  /// is not needed any more (for example the upload worked but the app
  /// closed before it could clear the local row).
  void _forgetUploadedAttempts(List<Challenge> list) {
    ChallengeAttemptStore? store = _attemptStore;
    if (store == null) {
      return;
    }
    for (Challenge challenge in list) {
      if (pendingIds.contains(challenge.id) && challenge.hasSubmitted(uid)) {
        pendingIds.remove(challenge.id);
        store.remove(challenge.id, uid).catchError((Object e) {
          debugPrint('Could not clear the saved attempt: $e');
        });
      }
    }
  }

  void _update() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription.cancel();
    _connectivitySubscription?.cancel();
    super.dispose();
  }
}
