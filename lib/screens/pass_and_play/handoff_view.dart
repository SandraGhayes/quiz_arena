import 'package:flutter/material.dart';
import '../../theme/app_spacing.dart';

/// "Pass the phone to ..." screen shown between two players' turns, so
/// nobody sees the next player's questions early.
class HandoffView extends StatelessWidget {
  final String playerName;
  final int turnNumber;
  final int totalPlayers;
  final int questionCount;
  final int timeLimitSeconds;
  final VoidCallback onReady;

  const HandoffView({
    super.key,
    required this.playerName,
    required this.turnNumber,
    required this.totalPlayers,
    required this.questionCount,
    required this.timeLimitSeconds,
    required this.onReady,
  });

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;
    ColorScheme colors = Theme.of(context).colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(context.spacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.phone_android, size: 72, color: colors.primary),
            SizedBox(height: context.spacing.lg),
            Text('Player $turnNumber of $totalPlayers',
                style: textTheme.titleMedium),
            SizedBox(height: context.spacing.sm),
            Text('Pass the phone to', style: textTheme.titleLarge),
            SizedBox(height: context.spacing.sm),
            Text(
              playerName,
              textAlign: TextAlign.center,
              style: textTheme.displaySmall?.copyWith(
                color: colors.primary,
              ),
            ),
            SizedBox(height: context.spacing.xl),
            Text(
              '$questionCount questions, $timeLimitSeconds seconds each.\n'
              'Everyone else: no peeking!',
              textAlign: TextAlign.center,
              style: textTheme.bodyLarge,
            ),
            SizedBox(height: context.spacing.xxl),
            FilledButton.icon(
              onPressed: onReady,
              icon: const Icon(Icons.play_arrow),
              label: const Text("I'm ready"),
            ),
          ],
        ),
      ),
    );
  }
}
