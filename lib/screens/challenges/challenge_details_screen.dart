import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/challenge.dart';
import '../../providers/challenges_provider.dart';
import 'challenge_play_screen.dart';
import '../../theme/app_spacing.dart';

/// One challenge: both scores, the winner when it's finished, and the
/// buttons to accept, decline or play. The opponent's score stays hidden
/// until you have played.
class ChallengeDetailsScreen extends StatefulWidget {
  final String challengeId;

  const ChallengeDetailsScreen({super.key, required this.challengeId});

  @override
  State<ChallengeDetailsScreen> createState() => _ChallengeDetailsScreenState();
}

class _ChallengeDetailsScreenState extends State<ChallengeDetailsScreen> {
  bool _busy = false;

  Future<void> _respond(bool accept) async {
    ChallengesProvider provider = context.read<ChallengesProvider>();
    setState(() => _busy = true);
    try {
      if (accept) {
        await provider.accept(widget.challengeId);
      } else {
        await provider.decline(widget.challengeId);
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

  Future<void> _forfeit(Challenge challenge) async {
    ChallengesProvider provider = context.read<ChallengesProvider>();
    setState(() => _busy = true);
    try {
      await provider.sendForfeit(challenge);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not send. Check your connection.'),
          ),
        );
      }
    }
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  void _play(Challenge challenge) {
    ChallengesProvider provider = context.read<ChallengesProvider>();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ChangeNotifierProvider(
          create: (context) => provider.createGame(challenge),
          child: const ChallengePlayScreen(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ChallengesProvider provider = context.watch<ChallengesProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Challenge')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: context.spacing.contentWidth),
            child: _buildBody(context, provider),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, ChallengesProvider provider) {
    if (provider.hasError) {
      return const Center(child: Text('Could not load this challenge.'));
    }
    if (provider.challenges == null) {
      return const Center(child: CircularProgressIndicator());
    }
    Challenge? challenge = provider.findChallenge(widget.challengeId);
    if (challenge == null) {
      return const Center(child: Text('This challenge no longer exists.'));
    }
    return _buildDetails(context, challenge, provider);
  }

  Widget _buildDetails(
    BuildContext context,
    Challenge challenge,
    ChallengesProvider provider,
  ) {
    TextTheme textTheme = Theme.of(context).textTheme;
    String uid = provider.uid;
    bool savedOnPhone = provider.hasPendingAttempt(challenge);
    String opponentUid = challenge.opponentUid(uid);
    String opponent = challenge.opponentNickname(uid);

    return SingleChildScrollView(
      padding: EdgeInsets.all(context.spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'You vs $opponent',
            textAlign: TextAlign.center,
            style: textTheme.headlineSmall,
          ),
          SizedBox(height: context.spacing.xs),
          Text(
            '${challenge.category ?? 'Any category'} • '
            '${challenge.difficulty ?? 'any difficulty'} • '
            '${challenge.questions.length} questions',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
          SizedBox(height: context.spacing.xl),
          if (challenge.isCompleted)
            _buildResultBanner(context, challenge, uid),
          if (!challenge.isCompleted)
            Text(
              provider.statusText(challenge),
              textAlign: TextAlign.center,
              style: textTheme.titleMedium,
            ),
          SizedBox(height: context.spacing.xl),
          _buildScoreCard(
            context,
            'You',
            challenge.scores[uid],
            true,
            savedOnPhone: savedOnPhone,
          ),
          _buildScoreCard(
            context,
            opponent,
            challenge.scores[opponentUid],
            challenge.hasSubmitted(uid) || challenge.isCompleted,
          ),
          SizedBox(height: context.spacing.xl),
          if (savedOnPhone) ...[
            OutlinedButton.icon(
              onPressed: provider.syncPending,
              icon: const Icon(Icons.cloud_upload),
              label: const Text('Send my score now'),
            ),
            SizedBox(height: context.spacing.md),
          ],
          if (provider.canRespond(challenge)) ...[
            FilledButton.icon(
              onPressed: _busy ? null : () => _respond(true),
              icon: const Icon(Icons.check),
              label: const Text('Accept'),
            ),
            SizedBox(height: context.spacing.md),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _respond(false),
              icon: const Icon(Icons.close),
              label: const Text('Decline'),
            ),
          ],
          if (provider.mustForfeit(challenge)) ...[
            const Text(
              'You started this challenge but never finished it, so it '
              "can't be played again. Send your result to finish it.",
              textAlign: TextAlign.center,
            ),
            SizedBox(height: context.spacing.md),
            FilledButton.icon(
              onPressed: _busy ? null : () => _forfeit(challenge),
              icon: const Icon(Icons.flag),
              label: const Text('Send 0 points'),
            ),
          ],
          if (provider.canPlay(challenge))
            FilledButton.icon(
              onPressed: () => _play(challenge),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Play now'),
            ),
        ],
      ),
    );
  }

  Widget _buildResultBanner(
    BuildContext context,
    Challenge challenge,
    String uid,
  ) {
    TextTheme textTheme = Theme.of(context).textTheme;
    ColorScheme colors = Theme.of(context).colorScheme;
    String title;
    IconData icon;
    Color color;
    if (challenge.isTie) {
      title = "It's a tie!";
      icon = Icons.handshake;
      color = colors.secondary;
    } else if (challenge.winnerUid == uid) {
      title = 'You win!';
      icon = Icons.emoji_events;
      color = colors.tertiary;
    } else {
      title = '${challenge.opponentNickname(uid)} wins!';
      icon = Icons.sentiment_dissatisfied;
      color = colors.error;
    }
    return Column(
      children: [
        Icon(icon, size: 72, color: color),
        SizedBox(height: context.spacing.sm),
        Text(
          title,
          textAlign: TextAlign.center,
          style: textTheme.headlineMedium,
        ),
      ],
    );
  }

  Widget _buildScoreCard(
    BuildContext context,
    String name,
    ChallengeScore? score,
    bool showScore, {
    bool savedOnPhone = false,
  }) {
    String subtitle;
    String trailing = '';
    if (score == null && savedOnPhone) {
      subtitle = 'Played, waiting to upload';
    } else if (score == null) {
      subtitle = 'Not played yet';
    } else if (!showScore) {
      subtitle = 'Played, play yours to see the score';
    } else {
      subtitle =
          '${score.correct} correct • '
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
