import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/leaderboard.dart';
import '../../providers/auth_provider.dart';
import '../../providers/leaderboard_provider.dart';
import '../../services/leaderboard_service.dart';
import '../../services/local_database.dart';
import '../../services/local_match_history.dart';
import '../../services/score_sync.dart';
import '../user_account/sign_up.dart';
import '../../theme/app_spacing.dart';

/// All-time and weekly rankings, top 50, with the player's own rank always
/// shown at the top. Pull down to refresh.
class LeaderboardScreen extends StatefulWidget {
  /// Tests pass a fake service here. The app leaves it null, so the
  /// provider uses the real Firestore one.
  final LeaderboardService? service;

  /// Sent when the player comes back to this tab.
  final Listenable? reload;

  const LeaderboardScreen({super.key, this.service, this.reload});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  int _reloadCount = 0;

  Future<void> _upgradeAccount() async {
    final scoreSync = context.read<ScoreSync?>();
    final upgraded = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => const SignUpScreen(isGuestUpgrade: true),
      ),
    );
    if (upgraded != true) return;

    await scoreSync?.syncNow();
    if (!mounted) return;
    setState(() => _reloadCount++);
  }

  @override
  Widget build(BuildContext context) {
    AuthViewModel auth = context.watch<AuthViewModel>();
    String uid = auth.currentUser!.uid;
    bool isGuest = auth.isGuest;
    final localDatabase = context.read<LocalDatabase?>();

    return ChangeNotifierProvider(
      key: ValueKey((uid, isGuest, _reloadCount)),
      create: (context) => LeaderboardProvider(
        uid,
        service: widget.service,
        isGuest: isGuest,
        reloadOn: widget.reload,
        local: localDatabase == null
            ? null
            : LocalMatchHistory(() => localDatabase.database),
      ),
      child: _LeaderboardView(isGuest: isGuest, onUpgrade: _upgradeAccount),
    );
  }
}

class _LeaderboardView extends StatelessWidget {
  final bool isGuest;
  final VoidCallback onUpgrade;

  const _LeaderboardView({required this.isGuest, required this.onUpgrade});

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
    if (!isGuest && provider.hasError) {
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
    if (!isGuest && (provider.global == null || provider.weekly == null)) {
      return const Center(child: CircularProgressIndicator());
    }
    return TabBarView(
      children: [
        _LeaderboardTab(
          leaderboard: provider.global,
          uid: provider.uid,
          isGuest: isGuest,
          guestPoints: provider.guestTotalPoints,
          hasError: provider.hasError,
          isLoading: provider.isLoading,
          subtitle: 'Total points',
          noRankText: 'No points yet',
          onRefresh: provider.load,
          onUpgrade: onUpgrade,
        ),
        _LeaderboardTab(
          leaderboard: provider.weekly,
          uid: provider.uid,
          isGuest: isGuest,
          guestPoints: provider.guestWeeklyPoints,
          hasError: provider.hasError,
          isLoading: provider.isLoading,
          subtitle: 'Best score this week',
          noRankText: 'No games yet this week',
          onRefresh: provider.load,
          onUpgrade: onUpgrade,
        ),
      ],
    );
  }
}

class _LeaderboardTab extends StatelessWidget {
  final Leaderboard? leaderboard;
  final String uid;
  final bool isGuest;
  final int? guestPoints;
  final bool hasError;
  final bool isLoading;
  final String subtitle;
  final String noRankText;
  final Future<void> Function() onRefresh;
  final VoidCallback onUpgrade;

  const _LeaderboardTab({
    required this.leaderboard,
    required this.uid,
    required this.isGuest,
    required this.guestPoints,
    required this.hasError,
    required this.isLoading,
    required this.subtitle,
    required this.noRankText,
    required this.onRefresh,
    required this.onUpgrade,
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
          title: Text(
            guestPoints == null
                ? (isLoading
                      ? 'Loading guest points…'
                      : 'Guest points unavailable')
                : '$guestPoints pts',
          ),
          subtitle: Text('$subtitle\nSign up to get ranked'),
          isThreeLine: true,
          trailing: TextButton(
            onPressed: onUpgrade,
            child: const Text('Sign up'),
          ),
        ),
      );
    }

    final board = leaderboard!;
    String rankText = board.myRank == null
        ? noRankText
        : 'Your rank: #${board.myRank}';

    return Card(
      margin: EdgeInsets.all(context.spacing.lg),
      color: Theme.of(context).colorScheme.primaryContainer,
      child: ListTile(
        leading: const Icon(Icons.person),
        title: Text(rankText),
        subtitle: Text(subtitle),
        trailing: Text(
          '${board.myPoints} pts',
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    );
  }

  Widget _buildList(BuildContext context) {
    final board = leaderboard;
    if (hasError || board == null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: context.spacing.xl),
          if (hasError) ...[
            const Center(child: Text('Could not load the leaderboard.')),
            Center(
              child: TextButton(
                onPressed: onRefresh,
                child: const Text('Try again'),
              ),
            ),
          ] else
            const Center(child: CircularProgressIndicator()),
        ],
      );
    }
    List<LeaderboardEntry> entries = board.entries;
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
