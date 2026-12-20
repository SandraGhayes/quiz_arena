import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/pass_and_play_game.dart';
import 'handoff_view.dart';
import 'question_view.dart';
import 'results_view.dart';
import '../../theme/app_spacing.dart';

/// Shows the right view for the current phase of the PassAndPlayGame.
/// Pressing back during a match asks before quitting.
class PassAndPlayGameScreen extends StatelessWidget {
  const PassAndPlayGameScreen({super.key});

  Future<bool> _confirmQuit(BuildContext context) async {
    bool? quit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Quit match?'),
        content: const Text('The scores from this match will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep playing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Quit'),
          ),
        ],
      ),
    );
    return quit ?? false;
  }

  @override
  Widget build(BuildContext context) {
    PassAndPlayGame game = context.watch<PassAndPlayGame>();
    bool inProgress =
        game.phase == GamePhase.handoff || game.phase == GamePhase.playing;

    return PopScope(
      canPop: !inProgress,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) {
          return;
        }
        bool quit = await _confirmQuit(context);
        if (quit && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Pass & Play')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: context.spacing.contentWidth,
              ),
              child: _buildBody(context, game),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, PassAndPlayGame game) {
    switch (game.phase) {
      case GamePhase.loading:
        return const Center(child: CircularProgressIndicator());
      case GamePhase.error:
        return _buildError(context, game);
      case GamePhase.handoff:
        return HandoffView(
          playerName: game.currentPlayer.name,
          turnNumber: game.currentPlayerIndex + 1,
          totalPlayers: game.players.length,
          questionCount: game.questions.length,
          timeLimitSeconds: PassAndPlayGame.timeLimitSeconds,
          onReady: game.startTurn,
        );
      case GamePhase.playing:
        return QuestionView(
          key: ValueKey(
            '${game.currentPlayerIndex}-${game.currentQuestionIndex}',
          ),
          playerName: game.currentPlayer.name,
          question: game.currentQuestion,
          questionNumber: game.currentQuestionIndex + 1,
          totalQuestions: game.questions.length,
          timeLimitSeconds: PassAndPlayGame.timeLimitSeconds,
          secondsLeft: game.secondsLeft,
          score: game.currentPlayer.score,
          answered: game.answered,
          selectedAnswer: game.selectedAnswer,
          onAnswer: game.chooseAnswer,
        );
      case GamePhase.finished:
        return ResultsView(
          game: game,
          onPlayAgain: game.restart,
          onExit: () => Navigator.of(context).pop(),
        );
    }
  }

  Widget _buildError(BuildContext context, PassAndPlayGame game) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(context.spacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: Theme.of(context).colorScheme.error,
            ),
            SizedBox(height: context.spacing.lg),
            Text(
              game.errorMessage ?? 'Something went wrong.',
              textAlign: TextAlign.center,
            ),
            SizedBox(height: context.spacing.xl),
            FilledButton(
              onPressed: game.restart,
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
