import 'package:flutter/material.dart';

import '../../models/player.dart';
import '../../models/question.dart';
import '../../providers/solo_game.dart';
import '../../theme/app_spacing.dart';

/// End of a solo game: the totals, whether the result was saved, and a
/// review of every question.
class SoloResultsView extends StatelessWidget {
  final SoloGame game;
  final VoidCallback onPlayAgain;
  final VoidCallback onHome;

  const SoloResultsView({
    super.key,
    required this.game,
    required this.onPlayAgain,
    required this.onHome,
  });

  String _formatTime(int ms) => '${(ms / 1000).toStringAsFixed(1)}s';

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;
    Player player = game.player;
    int skipped = player.answers.where((answer) => answer.skipped).length;
    int wrong = player.answers.length - player.correctCount - skipped;
    int accuracy = game.questions.isEmpty
        ? 0
        : (player.correctCount * 100 / game.questions.length).round();

    return ListView(
      padding: EdgeInsets.all(context.spacing.lg),
      children: [
        Text(
          '${player.score} points',
          textAlign: TextAlign.center,
          style: textTheme.headlineMedium,
        ),
        SizedBox(height: context.spacing.lg),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            _stat(context, 'Correct', '${player.correctCount}'),
            _stat(context, 'Wrong', '$wrong'),
            _stat(context, 'Skipped', '$skipped'),
            _stat(context, 'Accuracy', '$accuracy%'),
            _stat(context, 'Best streak', '${player.bestStreak}'),
            _stat(context, 'Total time', _formatTime(player.totalTimeMs)),
          ],
        ),
        SizedBox(height: context.spacing.md),
        _buildSaveStatus(context),
        SizedBox(height: context.spacing.lg),
        Text('Your answers', style: textTheme.titleLarge),
        SizedBox(height: context.spacing.sm),
        for (int i = 0; i < player.answers.length; i++)
          _buildAnswerTile(context, game.questions[i], player.answers[i]),
        SizedBox(height: context.spacing.lg),
        FilledButton.icon(
          onPressed: onPlayAgain,
          icon: const Icon(Icons.replay),
          label: const Text('Play again'),
        ),
        SizedBox(height: context.spacing.sm),
        OutlinedButton.icon(
          onPressed: onHome,
          icon: const Icon(Icons.home),
          label: const Text('Home'),
        ),
      ],
    );
  }

  Widget _stat(BuildContext context, String label, String value) {
    TextTheme textTheme = Theme.of(context).textTheme;
    return Chip(
      label: Text.rich(
        TextSpan(
          text: '$label: ',
          children: [
            TextSpan(
              text: value,
              style: textTheme.labelLarge?.copyWith(
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSaveStatus(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;
    ColorScheme colors = Theme.of(context).colorScheme;

    if (!game.canSave) {
      return Text(
        game.unsavedMessage ?? 'Guest games are not saved.',
        textAlign: TextAlign.center,
        style: textTheme.bodyMedium,
      );
    }
    switch (game.saveState) {
      case SaveState.idle:
      case SaveState.saving:
        return Text(
          'Saving your result...',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium,
        );
      case SaveState.saved:
        return Text(
          game.savedMessage ?? 'Saved to your history and the leaderboards.',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium,
        );
      case SaveState.failed:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                'Could not save your result.',
                style: textTheme.bodyMedium?.copyWith(color: colors.error),
              ),
            ),
            TextButton(onPressed: game.saveResult, child: const Text('Retry')),
          ],
        );
    }
  }

  Widget _buildAnswerTile(
    BuildContext context,
    Question question,
    PlayerAnswer answer,
  ) {
    ColorScheme colors = Theme.of(context).colorScheme;
    String yourAnswer = answer.skipped
        ? 'Skipped'
        : answer.answer ?? "Time's up";

    return Card(
      child: ListTile(
        leading: Icon(
          answer.isCorrect ? Icons.check_circle : Icons.cancel,
          color: answer.isCorrect ? colors.primary : colors.error,
        ),
        title: Text(question.text),
        subtitle: Text(
          'Your answer: $yourAnswer\n'
          'Correct answer: ${question.correctAnswer}\n'
          '${_formatTime(answer.timeMs)} • ${answer.points} pts',
        ),
        isThreeLine: true,
      ),
    );
  }
}
