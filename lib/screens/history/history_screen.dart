import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/game_result.dart';
import '../../models/player_stats.dart';
import '../../providers/auth_provider.dart';
import '../../providers/history_provider.dart';
import '../../services/local_database.dart';
import '../../services/local_match_history.dart';
import '../../services/result_service.dart';
import 'accuracy_charts.dart';
import '../../theme/app_spacing.dart';

/// Match history and statistics (accuracy charts, wins and losses, best
/// streak, accuracy per category).
class HistoryScreen extends StatelessWidget {
  /// Tests pass a fake service here. The app leaves it null, so the
  /// provider uses the real Firestore one.
  final ResultService? service;

  /// Sent when the player comes back to this tab.
  final Listenable? reload;

  const HistoryScreen({super.key, this.service, this.reload});

  @override
  Widget build(BuildContext context) {
    AuthViewModel auth = context.watch<AuthViewModel>();
    String uid = auth.currentUser!.uid;
    bool isGuest = auth.isGuest;
    LocalDatabase? localDatabase = Provider.of<LocalDatabase?>(
      context,
      listen: false,
    );

    return ChangeNotifierProvider(
      key: ValueKey((uid, isGuest)),
      create: (context) => HistoryProvider(
        uid,
        isGuest: isGuest,
        service: service,
        reloadOn: reload,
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
        body: _buildBody(context, provider),
      ),
    );
  }

  Widget _buildBody(BuildContext context, HistoryProvider provider) {
    if (provider.hasError) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Could not load your games.'),
            SizedBox(height: context.spacing.sm),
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
            content: const Text("You're offline."),
            actions: [
              TextButton(onPressed: provider.load, child: const Text('Retry')),
            ],
          ),
        Expanded(
          child: TabBarView(
            children: [
              _HistoryList(
                results: provider.results!,
                isGuest: provider.isGuest,
              ),
              _StatsView(stats: provider.stats!, isGuest: provider.isGuest),
            ],
          ),
        ),
      ],
    );
  }
}

class _HistoryList extends StatelessWidget {
  final List<GameResult> results;
  final bool isGuest;

  const _HistoryList({required this.results, required this.isGuest});

  String _formatDate(DateTime? date) {
    if (date == null) {
      return '';
    }
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final day = date.day.toString().padLeft(2, '0');
    final hour = (date.hour + 11) % 12 + 1;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour < 12 ? 'AM' : 'PM';
    return '$day ${months[date.month - 1]} ${date.year}, $hour:$minute $period';
  }

  IconData _iconFor(GameResult result) {
    if (!isGuest && result.waitingToUpload) {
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
        constraints: BoxConstraints(maxWidth: context.spacing.contentWidth),
        child: ListView.builder(
          padding: EdgeInsets.all(context.spacing.lg),
          itemCount: results.length,
          itemBuilder: (context, index) {
            GameResult result = results[index];
            String title = result.isChallenge
                ? 'Challenge vs ${result.opponentNickname ?? 'friend'}'
                : 'Solo game';
            final date = _formatDate(result.createdAt);
            return Card(
              child: ListTile(
                leading: Icon(_iconFor(result)),
                title: Text(title),
                subtitle: Text(
                  '${isGuest ? '' : '${result.resultText} · '}'
                  '${result.correct}/${result.totalQuestions} correct'
                  '${date.isEmpty ? '' : '\n$date'}',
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
  final bool isGuest;

  const _StatsView({required this.stats, required this.isGuest});

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: context.spacing.contentWidth),
        child: ListView(
          padding: EdgeInsets.all(context.spacing.lg),
          children: [
            if (isGuest)
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.stars_outlined),
                      title: const Text('Points earned'),
                      trailing: Text('${stats.totalPoints} pts'),
                    ),
                    _row('Games played', '${stats.gamesPlayed}'),
                    _row(
                      'Correct answers',
                      '${stats.correct} of ${stats.questions}',
                    ),
                    _row('Best streak', '${stats.bestStreak}'),
                  ],
                ),
              )
            else ...[
              Card(
                child: Padding(
                  padding: EdgeInsets.all(context.spacing.lg),
                  child: Column(
                    children: [
                      Text('Accuracy', style: textTheme.titleMedium),
                      SizedBox(height: context.spacing.sm),
                      AccuracyDonut(stats: stats),
                      SizedBox(height: context.spacing.sm),
                      Text('${stats.correct} of ${stats.questions} correct'),
                    ],
                  ),
                ),
              ),
              SizedBox(height: context.spacing.sm),
              Card(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    context.spacing.sm,
                    context.spacing.lg,
                    context.spacing.lg,
                    context.spacing.sm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(
                          left: context.spacing.sm,
                          bottom: context.spacing.md,
                        ),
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
              SizedBox(height: context.spacing.sm),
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
              SizedBox(height: context.spacing.lg),
              Text('By category', style: textTheme.titleLarge),
              SizedBox(height: context.spacing.sm),
              if (stats.categories.isEmpty)
                const Text('Play some games to see your categories.')
              else
                Card(
                  child: Padding(
                    padding: EdgeInsets.all(context.spacing.lg),
                    child: CategoryAccuracyBars(stats: stats),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return ListTile(title: Text(label), trailing: Text(value));
  }
}
