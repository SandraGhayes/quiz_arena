import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/solo_game.dart';
import 'countdown_view.dart';
import 'solo_question_view.dart';
import 'solo_results_view.dart';
import '../../theme/app_spacing.dart';

/// Shows the solo game. The SoloGame is created by the route above this
/// screen (see GameSetupScreen), so rebuilds and rotation keep the game.
class SoloGameScreen extends StatelessWidget {
  const SoloGameScreen({super.key});

  Future<bool> _confirmQuit(BuildContext context) async {
    bool? quit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Quit game?'),
        content: const Text('Your score from this game will be lost.'),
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
    SoloGame game = context.watch<SoloGame>();
    bool inProgress = game.phase == SoloPhase.playing;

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
        appBar: AppBar(title: const Text('Solo game')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: context.spacing.gameWidth),
              child: _buildBody(context, game),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, SoloGame game) {
    switch (game.phase) {
      case SoloPhase.setup:
      case SoloPhase.loading:
        return const Center(child: CircularProgressIndicator());
      case SoloPhase.error:
        return _buildError(context, game);
      case SoloPhase.countdown:
        return CountdownView(secondsLeft: game.countdown);
      case SoloPhase.playing:
        return SoloQuestionView(game: game);
      case SoloPhase.finished:
        return SoloResultsView(
          game: game,
          onPlayAgain: game.restart,
          onHome: () =>
              Navigator.of(context).popUntil((route) => route.isFirst),
        );
    }
  }

  Widget _buildError(BuildContext context, SoloGame game) {
    ColorScheme colors = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: EdgeInsets.all(context.spacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 64, color: colors.error),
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
            SizedBox(height: context.spacing.sm),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Back'),
            ),
          ],
        ),
      ),
    );
  }
}
