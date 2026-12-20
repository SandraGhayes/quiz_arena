import 'package:flutter/material.dart';

import '../../services/streak_calculator.dart';
import '../../theme/app_spacing.dart';

/// The number of days in a row the player has played.
class StreakCard extends StatelessWidget {
  final Streak streak;

  /// The history could not be read, so the number may be wrong.
  final bool unavailable;

  const StreakCard({super.key, required this.streak, this.unavailable = false});

  String get _message {
    if (unavailable) {
      return 'Your streak could not be loaded.';
    }
    if (streak.current == 0) {
      return 'Play today to start a streak.';
    }
    if (streak.endsTonight) {
      return 'Play today to keep it going.';
    }
    return 'Best streak: ${streak.best} ${streak.best == 1 ? 'day' : 'days'}';
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;
    final AppSpacing spacing = context.spacing;
    final bool alive = streak.current > 0;

    return Card(
      color: alive ? colors.tertiaryContainer : colors.surfaceContainerHighest,
      child: Padding(
        padding: spacing.page,
        child: Row(
          children: [
            Icon(
              Icons.local_fire_department,
              size: spacing.xxl + spacing.sm,
              color: alive ? colors.tertiary : colors.outline,
            ),
            SizedBox(width: spacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      // The number slides and fades when it changes.
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: Text(
                          '${streak.current}',
                          key: ValueKey(streak.current),
                          style: theme.textTheme.headlineMedium,
                        ),
                      ),
                      SizedBox(width: spacing.sm),
                      Flexible(
                        child: Text(
                          'day streak',
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  Text(_message, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
