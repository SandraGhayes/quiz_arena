import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/daily_challenge.dart';
import '../models/trivia_category.dart';
import '../services/daily_challenge_store.dart';
import '../services/play_history_source.dart';
import '../services/streak_calculator.dart';

/// The view-model of the home tab: the player's streak and today's daily
/// challenge. Created with the home screen, for the signed-in player.
class HomeProvider extends ChangeNotifier {
  final String uid;
  final PlayHistorySource _history;
  final DailyChallengeStore _dailyStore;
  final Future<List<TriviaCategory>> Function() _loadCategories;
  final DateTime Function() _clock;

  Streak streak = Streak.none;
  DailyChallenge? daily;
  bool dailyDone = false;
  bool isLoading = false;

  /// The play history could not be read, so the streak shown may be wrong.
  bool streakUnavailable = false;
  bool _disposed = false;
  final Completer<void> _loaded = Completer<void>();

  /// Finishes when the first read of everything is done, so a screen that
  /// opens straight into the daily challenge can wait for it.
  Future<void> get loaded => _loaded.future;

  HomeProvider({
    required this.uid,
    required this._history,
    required this._dailyStore,
    required this._loadCategories,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Reads everything again. Call it when the screen opens, when the player
  /// comes back from a game, and when a new day has started. A part that
  /// fails leaves the other parts working.
  Future<void> refresh() async {
    isLoading = true;
    _update();

    final DateTime now = _clock();

    try {
      streak = StreakCalculator.calculate(
        await _history.playTimes(uid),
        now: now,
      );
      streakUnavailable = false;
    } catch (error) {
      debugPrint('Could not read the play history: $error');
      streak = Streak.none;
      streakUnavailable = true;
    }

    List<TriviaCategory> categories = const [];
    try {
      categories = await _loadCategories();
    } catch (error) {
      // No category list (offline, first launch): the daily challenge
      // uses any category instead.
      debugPrint('Could not load the categories: $error');
    }
    final DailyChallenge today = DailyChallenge.forDay(now, categories);
    daily = today;
    try {
      dailyDone = await _dailyStore.isDone(uid, today);
    } catch (error) {
      debugPrint('Could not read the daily challenge flag: $error');
      dailyDone = false;
    }

    isLoading = false;
    _update();
    if (!_loaded.isCompleted) {
      _loaded.complete();
    }
  }

  /// Called when the player finishes today's daily challenge. The streak is
  /// worked out again at once, so the home screen is right when they return.
  Future<void> markDailyDone() async {
    final DailyChallenge? challenge = daily;
    if (challenge == null) {
      return;
    }
    dailyDone = true;
    _update();
    try {
      await _dailyStore.markDone(uid, challenge);
    } catch (error) {
      debugPrint('Could not save the daily challenge flag: $error');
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
    if (!_loaded.isCompleted) {
      _loaded.complete();
    }
    super.dispose();
  }
}
