import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/leaderboard_service.dart';

class LeaderboardScreen extends StatelessWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    String uid = FirebaseAuth.instance.currentUser!.uid;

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
        body: TabBarView(
          children: [
            _LeaderboardList(uid: uid, weekly: false),
            _LeaderboardList(uid: uid, weekly: true),
          ],
        ),
      ),
    );
  }
}

class _LeaderboardList extends StatefulWidget {
  final String uid;
  final bool weekly;

  const _LeaderboardList({required this.uid, required this.weekly});

  @override
  State<_LeaderboardList> createState() => _LeaderboardListState();
}

class _LeaderboardListState extends State<_LeaderboardList> {
  final LeaderboardService _service = LeaderboardService();
  late Future<Leaderboard> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Leaderboard> _load() {
    if (widget.weekly) {
      return _service.getWeekly(widget.uid);
    }
    return _service.getGlobal(widget.uid);
  }

  Future<void> _refresh() async {
    setState(() {
      _future = _load();
    });
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Leaderboard>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Could not load the leaderboard.'),
                const SizedBox(height: 8),
                TextButton(onPressed: _refresh, child: const Text('Try again')),
              ],
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        Leaderboard leaderboard = snapshot.data!;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                _buildMyRank(leaderboard),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _refresh,
                    child: _buildList(leaderboard),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMyRank(Leaderboard leaderboard) {
    String rankText = leaderboard.myRank == null
        ? 'No points yet this week'
        : 'Your rank: #${leaderboard.myRank}';
    String subtitle = widget.weekly
        ? 'Week ${LeaderboardService.currentWeekKey()}'
        : 'Total points';

    return Card(
      margin: const EdgeInsets.all(16),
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

  Widget _buildList(Leaderboard leaderboard) {
    List<LeaderboardEntry> entries = leaderboard.entries;
    if (entries.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 48),
          Center(child: Text('No scores yet. Play a challenge!')),
        ],
      );
    }

    List<int> ranks = [];
    for (int i = 0; i < entries.length; i++) {
      if (i > 0 && entries[i].points == entries[i - 1].points) {
        ranks.add(ranks[i - 1]);
      } else {
        ranks.add(i + 1);
      }
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        LeaderboardEntry entry = entries[index];
        bool isMe = entry.uid == widget.uid;
        return Card(
          child: ListTile(
            leading: CircleAvatar(child: Text('${ranks[index]}')),
            title: Text(
              isMe ? '${entry.nickname} (you)' : entry.nickname,
              style: TextStyle(
                fontWeight: isMe ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            trailing: Text('${entry.points} pts'),
          ),
        );
      },
    );
  }
}
