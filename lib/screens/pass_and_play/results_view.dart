import 'package:flutter/material.dart';

import '../../models/player.dart';
import '../../models/question.dart';
import '../../providers/pass_and_play_game.dart';

/// End of a pass-and-play match: the winner (or a tie), the standings with
/// shared ranks, and every player's answer to every question.
class ResultsView extends StatelessWidget {
  final PassAndPlayGame game;
  final VoidCallback onPlayAgain;
  final VoidCallback onExit;

  const ResultsView({
    super.key,
    required this.game,
    required this.onPlayAgain,
    required this.onExit,
  });

  String _formatTime(int ms) {
    return '${(ms / 1000).toStringAsFixed(1)}s';
  }

  String _title() {
    List<Player> winners = game.winners;
    if (winners.length > 1) {
      return "It's a tie!";
    }
    return '${winners.first.name} wins!';
  }

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;
    ColorScheme colors = Theme.of(context).colorScheme;
    List<Player> ranked = game.rankedPlayers;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.emoji_events, size: 72, color: colors.tertiary),
          const SizedBox(height: 8),
          Text(
            _title(),
            textAlign: TextAlign.center,
            style: textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          if (game.winners.length > 1)
            Text(
              game.winners.map((player) => player.name).join(' & '),
              textAlign: TextAlign.center,
              style: textTheme.titleMedium,
            ),
          const SizedBox(height: 24),
          Text('Standings', style: textTheme.titleLarge),
          const SizedBox(height: 8),
          ..._buildStandings(ranked, colors, textTheme),
          const SizedBox(height: 24),
          Text('Answers', style: textTheme.titleLarge),
          const SizedBox(height: 8),
          ..._buildAnswerReview(colors, textTheme),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onPlayAgain,
            icon: const Icon(Icons.replay),
            label: const Text('Play again'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onExit,
            icon: const Icon(Icons.home),
            label: const Text('Back to home'),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildStandings(
    List<Player> ranked,
    ColorScheme colors,
    TextTheme textTheme,
  ) {
    List<Widget> tiles = [];
    int rank = 0;

    for (int i = 0; i < ranked.length; i++) {
      Player player = ranked[i];
      bool sameAsPrevious = i > 0 &&
          ranked[i - 1].score == player.score &&
          ranked[i - 1].totalTimeMs == player.totalTimeMs;
      if (!sameAsPrevious) {
        rank = i + 1;
      }

      tiles.add(Card(
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: rank == 1
                ? colors.tertiaryContainer
                : colors.secondaryContainer,
            foregroundColor: rank == 1
                ? colors.onTertiaryContainer
                : colors.onSecondaryContainer,
            child: Text('$rank'),
          ),
          title: Text(player.name),
          subtitle: Text(
            '${player.correctCount}/${game.questions.length} correct • '
            '${_formatTime(player.totalTimeMs)} • '
            'best streak ${player.bestStreak}',
          ),
          trailing: Text(
            '${player.score} pts',
            style: textTheme.titleMedium,
          ),
        ),
      ));
    }

    return tiles;
  }

  List<Widget> _buildAnswerReview(ColorScheme colors, TextTheme textTheme) {
    List<Widget> tiles = [];

    for (int i = 0; i < game.questions.length; i++) {
      Question question = game.questions[i];

      tiles.add(Card(
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          title: Text('${i + 1}. ${question.text}'),
          subtitle: Text(
            'Answer: ${question.correctAnswer}',
            style: textTheme.bodyMedium?.copyWith(color: colors.primary),
          ),
          children: game.players.map((player) {
            PlayerAnswer answer = player.answers[i];
            return ListTile(
              dense: true,
              leading: Icon(
                answer.isCorrect ? Icons.check_circle : Icons.cancel,
                color: answer.isCorrect ? colors.primary : colors.error,
              ),
              title: Text(player.name),
              subtitle: Text(answer.answer ?? 'No answer (time ran out)'),
              trailing: Text('+${answer.points}'),
            );
          }).toList(),
        ),
      ));
    }

    return tiles;
  }
}
