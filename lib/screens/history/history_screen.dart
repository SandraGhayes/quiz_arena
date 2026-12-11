import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/game_result.dart';
import '../../models/player_stats.dart';
import '../../services/result_service.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<GameResult>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<GameResult>> _load() {
    String uid = FirebaseAuth.instance.currentUser!.uid;
    return ResultService().getMyResults(uid);
  }

  void _retry() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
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
        body: FutureBuilder<List<GameResult>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Could not load your games.'),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _retry,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            List<GameResult> results = snapshot.data!;
            return TabBarView(
              children: [
                _HistoryList(results: results),
                _StatsView(stats: PlayerStats(results)),
              ],
            );
          },
        ),
      ),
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

  String _percent(double value) => '${(value * 100).round()}%';

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;
    List<String> categoryNames = stats.categories.keys.toList()..sort();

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
                    Text(
                      _percent(stats.accuracy),
                      style: textTheme.displayMedium,
                    ),
                    Text('${stats.correct} of ${stats.questions} correct'),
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
            if (categoryNames.isEmpty)
              const Text('Play some games to see your categories.'),
            for (String name in categoryNames)
              Card(
                child: ListTile(
                  title: Text(name),
                  subtitle: Text(
                    '${stats.categories[name]!.games} games · '
                    '${stats.categories[name]!.correct}/'
                    '${stats.categories[name]!.questions} correct',
                  ),
                  trailing: Text(_percent(stats.categories[name]!.accuracy)),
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
