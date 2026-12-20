import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/challenge.dart';
import '../../providers/auth_provider.dart';
import '../../providers/challenges_provider.dart';
import '../widgets/guest_notice.dart';
import 'challenge_details_screen.dart';
import 'new_challenge_screen.dart';
import '../../theme/app_spacing.dart';

/// Friend challenges in three tabs (your turn, waiting, finished), with a
/// sent / received filter and a button to send a new challenge.
class ChallengesScreen extends StatelessWidget {
  const ChallengesScreen({super.key});

  void _openChallenge(BuildContext context, String challengeId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ChallengeDetailsScreen(challengeId: challengeId),
      ),
    );
  }

  void _newChallenge(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (context) => const NewChallengeScreen()));
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<AuthViewModel>().isGuest) {
      return Scaffold(
        appBar: AppBar(title: const Text('Friend Challenges')),
        body: const GuestNotice(
          icon: Icons.sports_kabaddi,
          message:
              'Friends find you by your nickname, and guests '
              "don't have one. Create a free account to send and "
              'receive challenges.',
        ),
      );
    }

    ChallengesProvider provider = context.watch<ChallengesProvider>();

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Friend Challenges'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Your turn'),
              Tab(text: 'Waiting'),
              Tab(text: 'Finished'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _newChallenge(context),
          icon: const Icon(Icons.add),
          label: const Text('New challenge'),
        ),
        body: _buildBody(context, provider),
      ),
    );
  }

  Widget _buildBody(BuildContext context, ChallengesProvider provider) {
    if (provider.hasError) {
      return const Center(child: Text('Could not load challenges.'));
    }
    if (provider.challenges == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            context.spacing.lg,
            context.spacing.md,
            context.spacing.lg,
            0,
          ),
          child: SegmentedButton<ChallengeFilter>(
            segments: const [
              ButtonSegment(value: ChallengeFilter.all, label: Text('All')),
              ButtonSegment(
                value: ChallengeFilter.sent,
                icon: Icon(Icons.call_made),
                label: Text('Sent'),
              ),
              ButtonSegment(
                value: ChallengeFilter.received,
                icon: Icon(Icons.call_received),
                label: Text('Received'),
              ),
            ],
            selected: {provider.filter},
            onSelectionChanged: (selection) =>
                provider.setFilter(selection.first),
          ),
        ),
        Expanded(
          child: TabBarView(
            children: [
              _buildList(
                context,
                provider,
                provider.yourTurn,
                'Nothing to play right now.',
              ),
              _buildList(
                context,
                provider,
                provider.waiting,
                'No challenges waiting on friends.',
              ),
              _buildList(
                context,
                provider,
                provider.finished,
                'No finished challenges yet.',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildList(
    BuildContext context,
    ChallengesProvider provider,
    List<Challenge> challenges,
    String emptyText,
  ) {
    if (challenges.isEmpty) {
      return Center(child: Text(emptyText));
    }
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: context.spacing.contentWidth),
        child: ListView.builder(
          padding: EdgeInsets.fromLTRB(
            context.spacing.lg,
            context.spacing.lg,
            context.spacing.lg,
            context.spacing.xxl * 3,
          ),
          itemCount: challenges.length,
          itemBuilder: (context, index) {
            Challenge challenge = challenges[index];
            String direction = challenge.isSentBy(provider.uid)
                ? 'Sent by you'
                : 'Received';
            return Card(
              child: ListTile(
                leading: Icon(_iconFor(challenge, provider)),
                title: Text('vs ${challenge.opponentNickname(provider.uid)}'),
                subtitle: Text(
                  '$direction · ${provider.statusText(challenge)}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openChallenge(context, challenge.id),
              ),
            );
          },
        ),
      ),
    );
  }

  IconData _iconFor(Challenge challenge, ChallengesProvider provider) {
    if (challenge.isDeclined) {
      return Icons.block;
    }
    if (challenge.isCompleted) {
      if (challenge.isTie) {
        return Icons.handshake;
      }
      return challenge.winnerUid == provider.uid
          ? Icons.emoji_events
          : Icons.flag;
    }
    if (provider.hasPendingAttempt(challenge)) {
      return Icons.cloud_upload;
    }
    if (provider.mustForfeit(challenge)) {
      return Icons.flag;
    }
    if (provider.canRespond(challenge)) {
      return Icons.mail;
    }
    if (provider.canPlay(challenge)) {
      return Icons.play_circle;
    }
    return Icons.hourglass_empty;
  }
}
