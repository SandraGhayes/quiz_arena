import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_notification.dart';
import '../providers/auth_provider.dart';
import '../providers/challenges_provider.dart';
import '../providers/home_provider.dart';
import '../providers/notification_coordinator.dart';

import '../theme/breakpoints.dart';
import 'challenges/challenge_details_screen.dart';
import 'history/history_screen.dart';
import 'home/home_tab.dart';
import 'home/shell_tab.dart';
import 'leaderboard/leaderboard_screen.dart';
import 'solo/game_setup_screen.dart';
import 'user_account/profile_screen.dart';

/// The screen after login: four tabs. A bar at the bottom on phones, a rail
/// at the side on tablets and in landscape (the second layout of the app).
///
/// A tab is built the first time it is opened and then kept, so it keeps its
/// scroll position and its data when the player switches tabs or rotates.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _Tab {
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget Function() build;

  const _Tab(this.label, this.icon, this.selectedIcon, this.build);
}

class _HomeScreenState extends State<HomeScreen> {
  late final List<_Tab> _tabs = [
    _Tab(
      'Home',
      Icons.home_outlined,
      Icons.home,
      () => HomeTab(onSelectTab: (ShellTab tab) => _select(tab.index)),
    ),
    _Tab(
      'Leaderboards',
      Icons.leaderboard_outlined,
      Icons.leaderboard,
      () => LeaderboardScreen(reload: _reload[ShellTab.leaderboards.index]),
    ),
    _Tab(
      'History',
      Icons.history,
      Icons.history_toggle_off,
      () => HistoryScreen(reload: _reload[ShellTab.history.index]),
    ),
    _Tab(
      'Profile',
      Icons.person_outline,
      Icons.person,
      () => ProfileScreen(reload: _reload[ShellTab.profile.index]),
    ),
  ];

  /// One signal per tab, sent when the player comes back to it. A kept tab
  /// reads its data again then, so points from a new game show up.
  final List<ValueNotifier<int>> _reload = List.generate(
    ShellTab.values.length,
    (_) => ValueNotifier<int>(0),
  );

  int _index = 0;
  final Set<int> _opened = {0};
  NotificationCoordinator? _notifications;

  @override
  void initState() {
    super.initState();
    _notifications = Provider.of<NotificationCoordinator?>(
      context,
      listen: false,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _startNotifications());
  }

  /// Turns the notification system on for the signed-in player. The home
  /// screen is the place for it: it exists exactly while someone is signed
  /// in, and it is the screen a tapped notification opens from.
  Future<void> _startNotifications() async {
    NotificationCoordinator? notifications = _notifications;
    if (notifications == null || !mounted) {
      return;
    }
    final AuthViewModel? auth = Provider.of<AuthViewModel?>(
      context,
      listen: false,
    );
    final ChallengesProvider? challenges = Provider.of<ChallengesProvider?>(
      context,
      listen: false,
    );
    String? uid = auth?.currentUser?.uid;
    if (uid == null) {
      return;
    }
    // Ready for a tap first: one that started the app is waiting.
    notifications.attachScreen(_openFromNotification);
    Future<void> started = notifications.start(uid);
    // Guests have no friends to challenge.
    if (challenges != null && !(auth?.isGuest ?? false)) {
      notifications.watchChallenges(challenges, () => challenges.challenges);
    }
    await started;
  }

  /// Opens the screen a notification is about.
  Future<void> _openFromNotification(NotificationTarget target) async {
    if (!mounted) {
      return;
    }
    final NavigatorState navigator = Navigator.of(context);
    // From a clean stack, so Back goes home and not to a game.
    navigator.popUntil((route) => route.isFirst);
    _select(ShellTab.home.index);

    switch (target.screen) {
      case NotificationScreen.streak:
        return;
      case NotificationScreen.challenge:
        await navigator.push(
          MaterialPageRoute<void>(
            builder: (context) =>
                ChallengeDetailsScreen(challengeId: target.challengeId!),
          ),
        );
      case NotificationScreen.daily:
        HomeProvider? home = _notifications?.home;
        if (home == null) {
          return;
        }
        await home.loaded;
        if (!mounted || home.daily == null || home.dailyDone) {
          return;
        }
        await navigator.push(
          MaterialPageRoute<void>(
            builder: (context) => GameSetupScreen(
              daily: home.daily,
              onDailyFinished: home.markDailyDone,
            ),
          ),
        );
        await home.refresh();
    }
  }

  @override
  void dispose() {
    NotificationCoordinator? notifications = _notifications;
    if (notifications != null) {
      // Signed out (or the app closed): no reminders for this player.
      notifications.stop();
    }
    for (ValueNotifier<int> reload in _reload) {
      reload.dispose();
    }
    super.dispose();
  }

  // The tabs move from the bar layout to the rail layout when the phone is
  // rotated. The key lets Flutter carry them over with their state, so
  // rotating never reloads a tab or loses its scroll position.
  final GlobalKey _tabsKey = GlobalKey();

  void _select(int index) {
    final bool comingBack = index != _index && _opened.contains(index);
    setState(() {
      _index = index;
      _opened.add(index);
    });
    if (comingBack) {
      _reload[index].value++;
    }
  }

  Widget _body() {
    return IndexedStack(
      key: _tabsKey,
      index: _index,
      children: [
        for (int i = 0; i < _tabs.length; i++)
          _opened.contains(i) ? _tabs[i].build() : const SizedBox.shrink(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool wide = Breakpoints.isWide(context);

    // Back from another tab goes to Home first, then leaves the app.
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _select(0);
        }
      },
      child: wide
          ? Scaffold(
              body: SafeArea(
                child: Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _index,
                      onDestinationSelected: _select,
                      destinations: [
                        for (_Tab tab in _tabs)
                          NavigationRailDestination(
                            icon: Icon(tab.icon),
                            selectedIcon: Icon(tab.selectedIcon),
                            label: Text(tab.label),
                          ),
                      ],
                    ),
                    Expanded(child: _body()),
                  ],
                ),
              ),
            )
          : Scaffold(
              body: _body(),
              bottomNavigationBar: NavigationBar(
                selectedIndex: _index,
                onDestinationSelected: _select,
                destinations: [
                  for (_Tab tab in _tabs)
                    NavigationDestination(
                      icon: Icon(tab.icon),
                      selectedIcon: Icon(tab.selectedIcon),
                      label: tab.label,
                    ),
                ],
              ),
            ),
    );
  }
}
