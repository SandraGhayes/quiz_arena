import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../models/challenge.dart';
import '../../services/challenge_service.dart';
import '../../services/user_service.dart';
import 'challenge_details_screen.dart';
import 'new_challenge_screen.dart';

class ChallengesScreen extends StatelessWidget {
  const ChallengesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    if (Firebase.apps.isEmpty) {
      return _buildMessage(
        'Friend challenges are not available yet because Firebase is not set up.',
      );
    }
    String? uid = UserService().currentUid;
    if (uid == null) {
      return _buildMessage('Log in to challenge your friends.');
    }
    return _ChallengeInbox(uid: uid);
  }

  Widget _buildMessage(String message) {
    return Scaffold(
      appBar: AppBar(title: const Text('Friend Challenges')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}

class _ChallengeInbox extends StatefulWidget {
  final String uid;

  const _ChallengeInbox({required this.uid});

  @override
  State<_ChallengeInbox> createState() => _ChallengeInboxState();
}

class _ChallengeInboxState extends State<_ChallengeInbox> {
  late final Stream<List<Challenge>> _stream;

  @override
  void initState() {
    super.initState();
    _stream = ChallengeService().watchMyChallenges(widget.uid);
  }

  void _openChallenge(String challengeId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ChallengeDetailsScreen(
          challengeId: challengeId,
          uid: widget.uid,
        ),
      ),
    );
  }

  void _newChallenge() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => NewChallengeScreen(uid: widget.uid),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
          onPressed: _newChallenge,
          icon: const Icon(Icons.add),
          label: const Text('New challenge'),
        ),
        body: StreamBuilder<List<Challenge>>(
          stream: _stream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(child: Text('Could not load challenges.'));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            String uid = widget.uid;
            List<Challenge> yourTurn = [];
            List<Challenge> waiting = [];
            List<Challenge> finished = [];
            for (Challenge challenge in snapshot.data!) {
              if (challenge.isCompleted || challenge.isDeclined) {
                finished.add(challenge);
              } else if (challenge.canRespond(uid) || challenge.canPlay(uid)) {
                yourTurn.add(challenge);
              } else {
                waiting.add(challenge);
              }
            }

            return TabBarView(
              children: [
                _buildList(yourTurn, 'Nothing to play right now.'),
                _buildList(waiting, 'No challenges waiting on friends.'),
                _buildList(finished, 'No finished challenges yet.'),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildList(List<Challenge> challenges, String emptyText) {
    if (challenges.isEmpty) {
      return Center(child: Text(emptyText));
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
          itemCount: challenges.length,
          itemBuilder: (context, index) {
            Challenge challenge = challenges[index];
            return Card(
              child: ListTile(
                leading: Icon(_iconFor(challenge)),
                title: Text('vs ${challenge.opponentNickname(widget.uid)}'),
                subtitle: Text(challenge.statusText(widget.uid)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openChallenge(challenge.id),
              ),
            );
          },
        ),
      ),
    );
  }

  IconData _iconFor(Challenge challenge) {
    if (challenge.isDeclined) {
      return Icons.block;
    }
    if (challenge.isCompleted) {
      if (challenge.isTie) {
        return Icons.handshake;
      }
      return challenge.winnerUid == widget.uid
          ? Icons.emoji_events
          : Icons.flag;
    }
    if (challenge.canRespond(widget.uid)) {
      return Icons.mail;
    }
    if (challenge.canPlay(widget.uid)) {
      return Icons.play_circle;
    }
    return Icons.hourglass_empty;
  }
}
