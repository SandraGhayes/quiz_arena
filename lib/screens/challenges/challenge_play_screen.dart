import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/challenge_game.dart';
import '../pass_and_play/question_view.dart';
import '../../theme/app_spacing.dart';

/// Plays one challenge with the shared QuestionView. The player gets one
/// try: leaving in the middle sends the score so far.
class ChallengePlayScreen extends StatelessWidget {
  const ChallengePlayScreen({super.key});

  Future<bool> _confirmQuit(BuildContext context) async {
    bool? quit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Quit challenge?'),
        content: const Text(
          'Your score so far will be sent and the rest counts as unanswered.',
        ),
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
    ChallengeGame game = context.watch<ChallengeGame>();
    bool canLeave =
        game.phase == ChallengePhase.ready ||
        game.phase == ChallengePhase.submitted ||
        game.phase == ChallengePhase.savedOffline ||
        game.phase == ChallengePhase.error;

    return PopScope(
      canPop: canLeave,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || game.phase != ChallengePhase.playing) {
          return;
        }
        bool quit = await _confirmQuit(context);
        if (quit) {
          await game.forfeit();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('vs ${game.challenge.opponentNickname(game.uid)}'),
          automaticallyImplyLeading: canLeave,
        ),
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

  Widget _buildBody(BuildContext context, ChallengeGame game) {
    switch (game.phase) {
      case ChallengePhase.ready:
        return _buildReady(context, game);
      case ChallengePhase.playing:
        return QuestionView(
          key: ValueKey(game.currentQuestionIndex),
          playerName: game.player.name,
          question: game.currentQuestion,
          questionNumber: game.currentQuestionIndex + 1,
          totalQuestions: game.questions.length,
          timeLimitSeconds: ChallengeGame.timeLimitSeconds,
          secondsLeft: game.secondsLeft,
          score: game.player.score,
          answered: game.answered,
          selectedAnswer: game.selectedAnswer,
          onAnswer: game.chooseAnswer,
        );
      case ChallengePhase.submitting:
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              SizedBox(height: context.spacing.lg),
              const Text('Sending your score...'),
            ],
          ),
        );
      case ChallengePhase.submitted:
        return _buildSubmitted(context, game);
      case ChallengePhase.savedOffline:
        return _buildSavedOffline(context, game);
      case ChallengePhase.error:
        return _buildError(context, game);
    }
  }

  Widget _buildReady(BuildContext context, ChallengeGame game) {
    TextTheme textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(context.spacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sports_esports, size: 72),
            SizedBox(height: context.spacing.lg),
            Text(
              '${game.questions.length} questions, '
              '${ChallengeGame.timeLimitSeconds} seconds each',
              textAlign: TextAlign.center,
              style: textTheme.titleLarge,
            ),
            SizedBox(height: context.spacing.sm),
            const Text(
              'You only get one try. If you leave during the game, '
              'your score so far is sent.',
              textAlign: TextAlign.center,
            ),
            SizedBox(height: context.spacing.xl),
            FilledButton.icon(
              onPressed: game.start,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Start'),
            ),
          ],
        ),
      ),
    );
  }

  String _seconds(int ms) => '${(ms / 1000).toStringAsFixed(1)}s';

  Widget _buildSubmitted(BuildContext context, ChallengeGame game) {
    TextTheme textTheme = Theme.of(context).textTheme;
    ColorScheme colors = Theme.of(context).colorScheme;
    return ListView(
      padding: EdgeInsets.all(context.spacing.xl),
      children: [
        Icon(Icons.check_circle, size: 72, color: colors.primary),
        SizedBox(height: context.spacing.lg),
        Text(
          '${game.player.score} points',
          textAlign: TextAlign.center,
          style: textTheme.headlineMedium,
        ),
        SizedBox(height: context.spacing.sm),
        Text(
          '${game.player.correctCount} of ${game.questions.length} correct '
          'in ${_seconds(game.player.totalTimeMs)}',
          textAlign: TextAlign.center,
        ),
        SizedBox(height: context.spacing.xl),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('See result'),
        ),
        SizedBox(height: context.spacing.xl),
        ..._buildReview(context, game),
      ],
    );
  }

  Widget _buildSavedOffline(BuildContext context, ChallengeGame game) {
    TextTheme textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: EdgeInsets.all(context.spacing.xl),
      children: [
        const Icon(Icons.cloud_off, size: 72),
        SizedBox(height: context.spacing.lg),
        Text(
          '${game.player.score} points',
          textAlign: TextAlign.center,
          style: textTheme.headlineMedium,
        ),
        SizedBox(height: context.spacing.sm),
        const Text(
          'No connection right now. Your score is saved on this phone '
          'and will be sent automatically when you are back online.',
          textAlign: TextAlign.center,
        ),
        SizedBox(height: context.spacing.xl),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('OK'),
        ),
        SizedBox(height: context.spacing.md),
        OutlinedButton(
          onPressed: game.retryUpload,
          child: const Text('Try again now'),
        ),
        SizedBox(height: context.spacing.xl),
        ..._buildReview(context, game),
      ],
    );
  }

  /// Each answer next to the correct one, with the time it took.
  List<Widget> _buildReview(BuildContext context, ChallengeGame game) {
    TextTheme textTheme = Theme.of(context).textTheme;
    ColorScheme colors = Theme.of(context).colorScheme;
    int count = game.player.answers.length < game.questions.length
        ? game.player.answers.length
        : game.questions.length;

    return [
      Text('Your answers', style: textTheme.titleLarge),
      SizedBox(height: context.spacing.sm),
      for (int i = 0; i < count; i++)
        Card(
          child: ListTile(
            leading: Icon(
              game.player.answers[i].isCorrect
                  ? Icons.check_circle
                  : Icons.cancel,
              color: game.player.answers[i].isCorrect
                  ? colors.primary
                  : colors.error,
            ),
            title: Text('${i + 1}. ${game.questions[i].text}'),
            subtitle: Text(
              'You: ${game.player.answers[i].answer ?? 'no answer'}\n'
              'Correct: ${game.questions[i].correctAnswer}',
            ),
            isThreeLine: true,
            trailing: Text(_seconds(game.player.answers[i].timeMs)),
          ),
        ),
    ];
  }

  Widget _buildError(BuildContext context, ChallengeGame game) {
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
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Back'),
            ),
          ],
        ),
      ),
    );
  }
}
