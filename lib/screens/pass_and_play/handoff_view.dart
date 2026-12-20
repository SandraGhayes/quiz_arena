import 'package:flutter/material.dart';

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
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.phone_android, size: 72, color: colors.primary),
            const SizedBox(height: 16),
            Text('Player $turnNumber of $totalPlayers',
                style: textTheme.titleMedium),
            const SizedBox(height: 8),
            Text('Pass the phone to', style: textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              playerName,
              textAlign: TextAlign.center,
              style: textTheme.displaySmall?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              '$questionCount questions, $timeLimitSeconds seconds each.\n'
              'Everyone else: no peeking!',
              textAlign: TextAlign.center,
              style: textTheme.bodyLarge,
            ),
            const SizedBox(height: 32),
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
