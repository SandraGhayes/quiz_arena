import 'package:flutter/material.dart';

import '../theme/breakpoints.dart';
import 'history/history_screen.dart';
import 'home/home_tab.dart';
import 'home/shell_tab.dart';
import 'leaderboard/leaderboard_screen.dart';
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
      () => const LeaderboardScreen(),
    ),
    _Tab(
      'History',
      Icons.history,
      Icons.history_toggle_off,
      () => const HistoryScreen(),
    ),
    _Tab(
      'Profile',
      Icons.person_outline,
      Icons.person,
      () => const ProfileScreen(),
    ),
  ];

  int _index = 0;
  final Set<int> _opened = {0};

  // The tabs move from the bar layout to the rail layout when the phone is
  // rotated. The key lets Flutter carry them over with their state, so
  // rotating never reloads a tab or loses its scroll position.
  final GlobalKey _tabsKey = GlobalKey();

  void _select(int index) {
    setState(() {
      _index = index;
      _opened.add(index);
    });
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
