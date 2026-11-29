import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/challenge.dart';
import '../../providers/challenge_game.dart';
import '../../services/challenge_service.dart';
import 'challenge_play_screen.dart';

class ChallengeDetailsScreen extends StatefulWidget {
  final String challengeId;
  final String uid;

  const ChallengeDetailsScreen({
    super.key,
    required this.challengeId,
    required this.uid,
  });

  @override
  State<ChallengeDetailsScreen> createState() => _ChallengeDetailsScreenState();
}

class _ChallengeDetailsScreenState extends State<ChallengeDetailsScreen> {
  final ChallengeService _service = ChallengeService();
  late final Stream<Challenge?> _stream;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _stream = _service.watchChallenge(widget.challengeId);
  }

  Future<void> _respond(bool accept) async {
    setState(() => _busy = true);
    try {
      if (accept) {
        await _service.accept(widget.challengeId, widget.uid);
      } else {
        await _service.decline(widget.challengeId, widget.uid);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Something went wrong. Try again.')),
        );
      }
    }
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  void _play(Challenge challenge) {
    String nickname = widget.uid == challenge.fromUid
        ? challenge.fromNickname
        : challenge.toNickname;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ChangeNotifierProvider(
          create: (context) => ChallengeGame(
            challenge: challenge,
            uid: widget.uid,
            nickname: nickname,
            challengeService: _service,
          ),
          child: const ChallengePlayScreen(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Challenge')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: StreamBuilder<Challenge?>(
              stream: _stream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Could not load this challenge.'),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                Challenge? challenge = snapshot.data;
                if (challenge == null) {
                  return const Center(
                    child: Text('This challenge no longer exists.'),
                  );
                }
                return _buildDetails(context, challenge);
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetails(BuildContext context, Challenge challenge) {
    TextTheme textTheme = Theme.of(context).textTheme;
    String uid = widget.uid;
    String opponentUid = challenge.opponentUid(uid);
    String opponent = challenge.opponentNickname(uid);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'You vs $opponent',
            textAlign: TextAlign.center,
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${challenge.category ?? 'Any category'} • '
            '${challenge.difficulty ?? 'any difficulty'} • '
            '${challenge.questions.length} questions',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: 24),
          if (challenge.isCompleted) _buildResultBanner(context, challenge),
          if (!challenge.isCompleted)
            Text(
              challenge.statusText(uid),
              textAlign: TextAlign.center,
              style: textTheme.titleMedium,
            ),
          const SizedBox(height: 24),
          _buildScoreCard(context, 'You', challenge.scores[uid], true),
          _buildScoreCard(
            context,
            opponent,
            challenge.scores[opponentUid],
            challenge.hasSubmitted(uid) || challenge.isCompleted,
          ),
          const SizedBox(height: 24),
          if (challenge.canRespond(uid)) ...[
            FilledButton.icon(
              onPressed: _busy ? null : () => _respond(true),
              icon: const Icon(Icons.check),
              label: const Text('Accept'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _respond(false),
              icon: const Icon(Icons.close),
              label: const Text('Decline'),
            ),
          ],
          if (challenge.canPlay(uid))
            FilledButton.icon(
              onPressed: () => _play(challenge),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Play now'),
            ),
        ],
      ),
    );
  }

  Widget _buildResultBanner(BuildContext context, Challenge challenge) {
    TextTheme textTheme = Theme.of(context).textTheme;
    String title;
    IconData icon;
    Color color;
    if (challenge.isTie) {
      title = "It's a tie!";
      icon = Icons.handshake;
      color = Colors.blueGrey;
    } else if (challenge.winnerUid == widget.uid) {
      title = 'You win!';
      icon = Icons.emoji_events;
      color = Colors.amber.shade600;
    } else {
      title = '${challenge.opponentNickname(widget.uid)} wins!';
      icon = Icons.sentiment_dissatisfied;
      color = Theme.of(context).colorScheme.error;
    }
    return Column(
      children: [
        Icon(icon, size: 72, color: color),
        const SizedBox(height: 8),
        Text(
          title,
          textAlign: TextAlign.center,
          style: textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildScoreCard(
    BuildContext context,
    String name,
    ChallengeScore? score,
    bool showScore,
  ) {
    String subtitle;
    String trailing = '';
    if (score == null) {
      subtitle = 'Not played yet';
    } else if (!showScore) {
      subtitle = 'Played, play yours to see the score';
    } else {
      subtitle = '${score.correct} correct • '
          '${(score.timeMs / 1000).toStringAsFixed(1)}s';
      trailing = '${score.points} pts';
    }
    return Card(
      child: ListTile(
        leading: const Icon(Icons.person),
        title: Text(name),
        subtitle: Text(subtitle),
        trailing: Text(
          trailing,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    );
  }
}
