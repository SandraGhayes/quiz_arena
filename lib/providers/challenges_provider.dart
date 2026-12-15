import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/challenge.dart';
import '../models/question.dart';
import '../services/challenge_service.dart';
import '../services/question_source.dart';
import '../services/user_service.dart';
import 'challenge_game.dart';

class ChallengesProvider extends ChangeNotifier {
  final String uid;
  final QuestionSource questionSource;
  final ChallengeService _challengeService;
  final UserService _userService;
  late final StreamSubscription<List<Challenge>> _subscription;

  List<Challenge>? challenges;
  bool hasError = false;

  ChallengesProvider({
    required this.uid,
    required this.questionSource,
    ChallengeService? challengeService,
    UserService? userService,
  })  : _challengeService = challengeService ?? ChallengeService(),
        _userService = userService ?? UserService() {
    _subscription = _challengeService.watchMyChallenges(uid).listen(
      (list) {
        challenges = list;
        hasError = false;
        notifyListeners();
      },
      onError: (Object error) {
        hasError = true;
        notifyListeners();
      },
    );
  }

  List<Challenge> get yourTurn {
    return (challenges ?? [])
        .where((challenge) =>
            !challenge.isCompleted &&
            !challenge.isDeclined &&
            (challenge.canRespond(uid) || challenge.canPlay(uid)))
        .toList();
  }

  List<Challenge> get waiting {
    return (challenges ?? [])
        .where((challenge) =>
            !challenge.isCompleted &&
            !challenge.isDeclined &&
            !challenge.canRespond(uid) &&
            !challenge.canPlay(uid))
        .toList();
  }

  List<Challenge> get finished {
    return (challenges ?? [])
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
    return ChallengeGame(
      challenge: challenge,
      uid: uid,
      nickname: challenge.nicknameOf(uid),
      challengeService: _challengeService,
    );
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
