import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/game_result.dart';
import '../../models/player_stats.dart';
import '../../providers/auth_provider.dart';
import '../../providers/history_provider.dart';
import '../../services/local_database.dart';
import '../../services/local_match_history.dart';
import '../../services/result_service.dart';
import '../widgets/guest_notice.dart';
import 'accuracy_charts.dart';

/// Match history and statistics (accuracy charts, wins and losses, best
/// streak, accuracy per category).
class HistoryScreen extends StatelessWidget {
  /// Tests pass a fake service here. The app leaves it null, so the
  /// provider uses the real Firestore one.
  final ResultService? service;

  const HistoryScreen({super.key, this.service});

  @override
  Widget build(BuildContext context) {
    AuthViewModel auth = context.watch<AuthViewModel>();
    if (auth.isGuest) {
      return Scaffold(
        appBar: AppBar(title: const Text('History & Stats')),
        body: const GuestNotice(
          icon: Icons.history,
          message: "Guest games aren't saved. Create a free account to "
              'keep your match history and see your accuracy charts.',
        ),
      );
    }
    String uid = auth.currentUser!.uid;
    LocalDatabase? localDatabase = Provider.of<LocalDatabase?>(
      context,
      listen: false,
    );

    return ChangeNotifierProvider(
      key: ValueKey(uid),
      create: (context) => HistoryProvider(
        uid,
        service: service,
        local: localDatabase == null
            ? null
            : LocalMatchHistory(() => localDatabase.database),
      ),
      child: const _HistoryView(),
    );
  }
}

class _HistoryView extends StatelessWidget {
  const _HistoryView();

  @override
  Widget build(BuildContext context) {
    HistoryProvider provider = context.watch<HistoryProvider>();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('History & Stats'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Match history'),
              Tab(text: 'Stats'),
            ],
          ),
        ),
        body: _buildBody(provider),
      ),
    );
  }

  Widget _buildBody(HistoryProvider provider) {
    if (provider.hasError) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Could not load your games.'),
            const SizedBox(height: 8),
            TextButton(
              onPressed: provider.load,
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    if (provider.results == null || provider.stats == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      children: [
        if (provider.isOffline)
          MaterialBanner(
            leading: const Icon(Icons.cloud_off),
            content: const Text(
              "You're offline. Showing the games saved on this phone.",
            ),
            actions: [
              TextButton(
                onPressed: provider.load,
                child: const Text('Retry'),
              ),
            ],
          ),
        Expanded(
          child: TabBarView(
            children: [
              _HistoryList(results: provider.results!),
              _StatsView(stats: provider.stats!),
            ],
          ),
        ),
      ],
    );
  }
}

class _HistoryList extends StatelessWidget {
  final List<GameResult> results;

  const _HistoryList({required this.results});

  String _formatDate(DateTime? date) {
    if (date == null) {
      return '';
    }
    String minute = date.minute.toString().padLeft(2, '0');
    return '${date.day}/${date.month}/${date.year} ${date.hour}:$minute';
  }

  IconData _iconFor(GameResult result) {
    if (result.waitingToUpload) {
      return Icons.cloud_upload;
    }
    if (!result.isChallenge) {
      return Icons.person;
    }
    if (result.outcome == GameResult.win) {
      return Icons.emoji_events;
    }
    if (result.outcome == GameResult.loss) {
      return Icons.flag;
    }
    if (result.outcome == GameResult.tie) {
      return Icons.handshake;
    }
    if (result.outcome == GameResult.declined) {
      return Icons.block;
    }
    return Icons.hourglass_empty;
  }

  @override
  Widget build(BuildContext context) {
    if (results.isEmpty) {
      return const Center(child: Text('No games played yet.'));
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: results.length,
          itemBuilder: (context, index) {
            GameResult result = results[index];
            String title = result.isChallenge
                ? 'Challenge vs ${result.opponentNickname ?? 'friend'}'
                : 'Solo game';
            return Card(
              child: ListTile(
                leading: Icon(_iconFor(result)),
                title: Text(title),
                subtitle: Text(
                  '${result.resultText} · '
                  '${result.correct}/${result.totalQuestions} correct\n'
                  '${_formatDate(result.createdAt)}',
                ),
                isThreeLine: true,
                trailing: Text('${result.points} pts'),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _StatsView extends StatelessWidget {
  final PlayerStats stats;

  const _StatsView({required this.stats});

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text('Accuracy', style: textTheme.titleMedium),
                    const SizedBox(height: 8),
                    AccuracyDonut(stats: stats),
                    const SizedBox(height: 8),
                    Text('${stats.correct} of ${stats.questions} correct'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 8, bottom: 12),
                      child: Text(
                        'Accuracy in your last '
                        '${PlayerStats.recentGameCount} games',
                        style: textTheme.titleMedium,
                      ),
                    ),
                    RecentAccuracyChart(accuracy: stats.recentAccuracy),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  _row('Games played', '${stats.gamesPlayed}'),
                  _row('Challenge wins', '${stats.wins}'),
                  _row('Challenge losses', '${stats.losses}'),
                  _row('Challenge ties', '${stats.ties}'),
                  _row('Best streak', '${stats.bestStreak}'),
                  _row('Points earned', '${stats.totalPoints}'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text('By category', style: textTheme.titleLarge),
            const SizedBox(height: 8),
            if (stats.categories.isEmpty)
              const Text('Play some games to see your categories.')
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: CategoryAccuracyBars(stats: stats),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return ListTile(
      title: Text(label),
      trailing: Text(value),
    );
  }
}
