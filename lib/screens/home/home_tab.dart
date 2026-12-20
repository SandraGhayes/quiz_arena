import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/profile_provider.dart';
import '../../services/api_question_source.dart';
import '../../services/daily_challenge_store.dart';
import '../../services/local_database.dart';
import '../../services/play_history_source.dart';
import '../../theme/app_spacing.dart';
import '../../theme/breakpoints.dart';
import '../challenges/challenges_screen.dart';
import '../packs/pack_list_screen.dart';
import '../pass_and_play/pass_and_play_setup_screen.dart';
import '../settings/settings_screen.dart';
import '../solo/game_setup_screen.dart';
import 'daily_challenge_card.dart';
import 'mode_card.dart';
import 'streak_card.dart';

/// The first tab: greeting, streak, daily challenge and the four ways to
/// play. On a phone everything is one scrolling column; on a tablet or in
/// landscape the streak and daily challenge sit beside the game modes.
class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<HomeProvider>(
      create: (context) => _createProvider(context)..refresh(),
      child: const _HomeView(),
    );
  }

  /// Takes what the app provides. A missing piece (some tests have no local
  /// database or API) gives an empty streak and an "any category" challenge.
  HomeProvider _createProvider(BuildContext context) {
    final String uid =
        Provider.of<AuthViewModel?>(context, listen: false)?.currentUser?.uid ??
        '';
    final LocalDatabase? database = Provider.of<LocalDatabase?>(
      context,
      listen: false,
    );
    final ApiQuestionSource? api = Provider.of<ApiQuestionSource?>(
      context,
      listen: false,
    );

    return HomeProvider(
      uid: uid,
      history:
          Provider.of<PlayHistorySource?>(context, listen: false) ??
          (database == null
              ? const NoPlayHistory()
              : LocalPlayHistorySource(() => database.database)),
      dailyStore:
          Provider.of<DailyChallengeStore?>(context, listen: false) ??
          PreferencesDailyChallengeStore(),
      loadCategories: () async => api?.getCategories() ?? const [],
    );
  }
}

class _HomeView extends StatelessWidget {
  const _HomeView();

  /// Opens a screen, and reads the streak and daily challenge again when the
  /// player comes back from it.
  Future<void> _open(BuildContext context, Widget screen) async {
    final HomeProvider home = context.read<HomeProvider>();
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (context) => screen));
    await home.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final HomeProvider home = context.watch<HomeProvider>();
    final AppSpacing spacing = context.spacing;

    final List<Widget> intro = [
      _Greeting(),
      SizedBox(height: spacing.lg),
      StreakCard(streak: home.streak, unavailable: home.streakUnavailable),
      SizedBox(height: spacing.md),
      DailyChallengeCard(
        challenge: home.daily,
        done: home.dailyDone,
        onPlay: () => _open(
          context,
          GameSetupScreen(
            daily: home.daily,
            onDailyFinished: home.markDailyDone,
          ),
        ),
      ),
    ];
    final Widget modes = _ModeGrid(
      cards: [
        ModeCard(
          icon: Icons.person,
          title: 'Solo',
          subtitle: 'Beat the clock on your own',
          onTap: () => _open(context, const GameSetupScreen()),
        ),
        ModeCard(
          icon: Icons.groups,
          title: 'Pass & Play',
          subtitle: '2 to 4 players, one phone',
          onTap: () => _open(context, const PassAndPlaySetupScreen()),
        ),
        ModeCard(
          icon: Icons.sports_kabaddi,
          title: 'Challenge a friend',
          subtitle: 'Same questions, beat their score',
          onTap: () => _open(context, const ChallengesScreen()),
        ),
        ModeCard(
          icon: Icons.library_books,
          title: 'Custom packs',
          subtitle: 'Make and share your own',
          onTap: () => _open(context, const PackListScreen()),
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quiz Arena'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
            onPressed: () => _open(context, const SettingsScreen()),
          ),
        ],
      ),
      body: SafeArea(
        child: Breakpoints.isWide(context)
            ? Padding(
                padding: spacing.page,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: intro,
                        ),
                      ),
                    ),
                    SizedBox(width: spacing.lg),
                    Expanded(
                      flex: 3,
                      child: SingleChildScrollView(child: modes),
                    ),
                  ],
                ),
              )
            : ListView(
                padding: spacing.page,
                children: [
                  ...intro,
                  SizedBox(height: spacing.xl),
                  modes,
                ],
              ),
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final bool isGuest = Provider.of<AuthViewModel?>(context)?.isGuest ?? false;
    final String? nickname = Provider.of<ProfileProvider?>(context)
        ?.profile
        ?.nickname;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String name = isGuest || nickname == null || nickname.isEmpty
        ? 'Guest'
        : nickname;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Hello, $name', style: textTheme.headlineSmall),
        Text('Ready for a quiz?', style: textTheme.bodyLarge),
      ],
    );
  }
}

/// The mode cards in as many columns as fit. The height follows the text
/// size so large text never overflows.
class _ModeGrid extends StatelessWidget {
  final List<Widget> cards;

  const _ModeGrid({required this.cards});

  @override
  Widget build(BuildContext context) {
    final AppSpacing spacing = context.spacing;
    final double height = MediaQuery.textScalerOf(context)
        .scale(ModeCard.baseHeight);

    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: spacing.contentWidth / 2.5,
        mainAxisExtent: height,
        mainAxisSpacing: spacing.md,
        crossAxisSpacing: spacing.md,
      ),
      children: cards,
    );
  }
}
