import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/leaderboard.dart';
import '../../providers/auth_provider.dart';
import '../../providers/leaderboard_provider.dart';
import '../../services/leaderboard_service.dart';
import '../user_account/sign_up.dart';
import '../../theme/app_spacing.dart';

/// All-time and weekly rankings, top 50, with the player's own rank always
/// shown at the top. Pull down to refresh.
class LeaderboardScreen extends StatelessWidget {
  /// Tests pass a fake service here. The app leaves it null, so the
  /// provider uses the real Firestore one.
  final LeaderboardService? service;

  const LeaderboardScreen({super.key, this.service});

  @override
  Widget build(BuildContext context) {
    AuthViewModel auth = context.watch<AuthViewModel>();
    String uid = auth.currentUser!.uid;

    return ChangeNotifierProvider(
      key: ValueKey(uid),
      create: (context) => LeaderboardProvider(uid, service: service),
      child: _LeaderboardView(isGuest: auth.isGuest),
    );
  }
}

class _LeaderboardView extends StatelessWidget {
  final bool isGuest;

  const _LeaderboardView({required this.isGuest});

  @override
  Widget build(BuildContext context) {
    LeaderboardProvider provider = context.watch<LeaderboardProvider>();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Leaderboards'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'All time'),
              Tab(text: 'This week'),
            ],
          ),
        ),
        body: _buildBody(context, provider),
      ),
    );
  }

  Widget _buildBody(BuildContext context, LeaderboardProvider provider) {
    if (provider.hasError) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Could not load the leaderboard.'),
            SizedBox(height: context.spacing.sm),
            TextButton(
              onPressed: provider.load,
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    if (provider.global == null || provider.weekly == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return TabBarView(
      children: [
        _LeaderboardTab(
          leaderboard: provider.global!,
          uid: provider.uid,
          isGuest: isGuest,
          subtitle: 'Total points',
          noRankText: 'No points yet',
          onRefresh: provider.load,
        ),
        _LeaderboardTab(
          leaderboard: provider.weekly!,
          uid: provider.uid,
          isGuest: isGuest,
          subtitle: 'Best game in week ${provider.weekKey}',
          noRankText: 'No games yet this week',
          onRefresh: provider.load,
        ),
      ],
    );
  }
}

class _LeaderboardTab extends StatelessWidget {
  final Leaderboard leaderboard;
  final String uid;
  final bool isGuest;
  final String subtitle;
  final String noRankText;
  final Future<void> Function() onRefresh;

  const _LeaderboardTab({
    required this.leaderboard,
    required this.uid,
    required this.isGuest,
    required this.subtitle,
    required this.noRankText,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: context.spacing.contentWidth),
        child: Column(
          children: [
            _buildMyRank(context),
            Expanded(
              child: RefreshIndicator(
                onRefresh: onRefresh,
                child: _buildList(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMyRank(BuildContext context) {
    if (isGuest) {
      return Card(
        margin: EdgeInsets.all(context.spacing.lg),
        color: Theme.of(context).colorScheme.primaryContainer,
        child: ListTile(
          leading: const Icon(Icons.person_outline),
          title: const Text("Guests aren't ranked"),
          subtitle: const Text('Create an account to get on the leaderboards'),
          trailing: TextButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) =>
                      const SignUpScreen(isGuestUpgrade: true),
                ),
              );
            },
            child: const Text('Sign up'),
          ),
        ),
      );
    }

    String rankText = leaderboard.myRank == null
        ? noRankText
        : 'Your rank: #${leaderboard.myRank}';

    return Card(
      margin: EdgeInsets.all(context.spacing.lg),
      color: Theme.of(context).colorScheme.primaryContainer,
      child: ListTile(
        leading: const Icon(Icons.person),
        title: Text(rankText),
        subtitle: Text(subtitle),
        trailing: Text(
          '${leaderboard.myPoints} pts',
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    );
  }

  Widget _buildList(BuildContext context) {
    List<LeaderboardEntry> entries = leaderboard.entries;
    if (entries.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: context.spacing.xxl * 1.5),
          const Center(
            child: Text('No scores yet. Play a solo game or a challenge!'),
          ),
        ],
      );
    }

    List<int> ranks = Leaderboard.sharedRanks(
      entries.map((entry) => entry.points).toList(),
    );

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        context.spacing.lg,
        0,
        context.spacing.lg,
        context.spacing.lg,
      ),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        TextTheme textTheme = Theme.of(context).textTheme;
        ColorScheme colors = Theme.of(context).colorScheme;
        LeaderboardEntry entry = entries[index];
        bool isMe = entry.uid == uid;
        return Card(
          color: isMe ? colors.secondaryContainer : null,
          child: ListTile(
            leading: CircleAvatar(child: Text('${ranks[index]}')),
            title: Text(
              isMe ? '${entry.nickname} (you)' : entry.nickname,
              style: isMe ? textTheme.titleMedium : textTheme.bodyLarge,
            ),
            trailing: Text('${entry.points} pts'),
          ),
        );
      },
    );
  }
}
