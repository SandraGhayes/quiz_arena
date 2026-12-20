import 'package:flutter/material.dart';

import '../../models/daily_challenge.dart';
import '../../theme/app_spacing.dart';

/// Today's daily challenge: open to play, or done until tomorrow.
class DailyChallengeCard extends StatelessWidget {
  final DailyChallenge? challenge;
  final bool done;
  final VoidCallback onPlay;

  const DailyChallengeCard({
    super.key,
    required this.challenge,
    required this.done,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;
    final AppSpacing spacing = context.spacing;

    return Card(
      color: done ? colors.surfaceContainerHighest : colors.primaryContainer,
      child: Padding(
        padding: spacing.page,
        // The card fades between "play it" and "done" when the game ends.
        child: AnimatedCrossFade(
          duration: const Duration(milliseconds: 300),
          crossFadeState: done
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          firstChild: _open(theme, spacing),
          secondChild: _done(theme, spacing),
        ),
      ),
    );
  }

  Widget _open(ThemeData theme, AppSpacing spacing) {
    final ColorScheme colors = theme.colorScheme;
    final DailyChallenge? today = challenge;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.today, color: colors.onPrimaryContainer),
            SizedBox(width: spacing.sm),
            Expanded(
              child: Text(
                'Daily challenge',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: colors.onPrimaryContainer,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: spacing.sm),
        Text(
          today == null
              ? 'Getting today\'s challenge...'
              : '${today.categoryLabel}, '
                    '${DailyChallenge.questionCount} questions',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colors.onPrimaryContainer,
          ),
        ),
        SizedBox(height: spacing.md),
        FilledButton(
          key: const ValueKey('playDaily'),
          onPressed: today == null ? null : onPlay,
          child: const Text('Play'),
        ),
      ],
    );
  }

  Widget _done(ThemeData theme, AppSpacing spacing) {
    final ColorScheme colors = theme.colorScheme;

    return Row(
      key: const ValueKey('dailyDone'),
      children: [
        Icon(Icons.check_circle, color: colors.primary),
        SizedBox(width: spacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Daily challenge done', style: theme.textTheme.titleLarge),
              Text(
                'Come back tomorrow for a new one.',
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
