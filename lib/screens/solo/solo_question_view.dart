import 'package:flutter/material.dart';

import '../../providers/solo_game.dart';

/// One solo question. Only shows what SoloGame holds and calls its
/// methods, so rotating the screen never loses the game state.
class SoloQuestionView extends StatelessWidget {
  final SoloGame game;

  const SoloQuestionView({super.key, required this.game});

  bool get _skipped =>
      game.answered &&
      game.player.answers.isNotEmpty &&
      game.player.answers.last.skipped;

  String _feedbackText() {
    if (_skipped) {
      return 'Skipped';
    }
    if (game.selectedAnswer == null) {
      return "Time's up!";
    }
    if (game.currentQuestion.isCorrect(game.selectedAnswer)) {
      return 'Correct!';
    }
    return 'Wrong!';
  }

  /// After answering, the correct answer is highlighted, and a wrong pick
  /// is shown in the error colour.
  ButtonStyle? _answerStyle(ColorScheme colors, String answer) {
    if (!game.answered) {
      return null;
    }
    if (game.currentQuestion.isCorrect(answer)) {
      return FilledButton.styleFrom(
        backgroundColor: colors.primaryContainer,
        foregroundColor: colors.onPrimaryContainer,
      );
    }
    if (answer == game.selectedAnswer) {
      return FilledButton.styleFrom(
        backgroundColor: colors.errorContainer,
        foregroundColor: colors.onErrorContainer,
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;
    ColorScheme colors = Theme.of(context).colorScheme;
    bool lowTime = game.secondsLeft <= 5;
    var question = game.currentQuestion;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Question ${game.currentQuestionIndex + 1} of '
                  '${game.questions.length}',
                  style: textTheme.titleMedium,
                ),
              ),
              Text('${game.player.score} pts', style: textTheme.titleSmall),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: LinearProgressIndicator(
                  value: game.secondsLeft / SoloGame.timeLimitSeconds,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                  color: lowTime ? colors.error : colors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${game.secondsLeft}s',
                style: textTheme.titleMedium?.copyWith(
                  color: lowTime ? colors.error : null,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            '${question.category} • ${question.difficulty}',
            textAlign: TextAlign.center,
            style: textTheme.labelLarge?.copyWith(color: colors.secondary),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                question.text,
                textAlign: TextAlign.center,
                style: textTheme.titleLarge,
              ),
            ),
          ),
          const SizedBox(height: 24),
          IgnorePointer(ignoring: game.answered, child: _buildAnswers(context)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: game.canUseFiftyFifty ? game.useFiftyFifty : null,
                  icon: const Icon(Icons.filter_2),
                  label: const Text('50/50'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: game.canUseSkip ? game.useSkip : null,
                  icon: const Icon(Icons.skip_next),
                  label: const Text('Skip'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (game.answered)
            Text(
              _feedbackText(),
              textAlign: TextAlign.center,
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
        ],
      ),
    );
  }

  /// One column on phones; a 2x2 grid in landscape or on wide screens.
  Widget _buildAnswers(BuildContext context) {
    ColorScheme colors = Theme.of(context).colorScheme;
    List<String> answers = game.currentQuestion.answers
        .where((answer) => !game.hiddenAnswers.contains(answer))
        .toList();
    bool useGrid =
        MediaQuery.orientationOf(context) == Orientation.landscape ||
        MediaQuery.sizeOf(context).width >= 600;

    List<Widget> buttons = [
      for (String answer in answers)
        FilledButton.tonal(
          style: _answerStyle(colors, answer),
          onPressed: () => game.chooseAnswer(answer),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(answer, textAlign: TextAlign.center),
          ),
        ),
    ];

    if (useGrid) {
      return GridView.count(
        key: const ValueKey('answerGrid'),
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: buttons,
      );
    }
    return Column(
      key: const ValueKey('answerColumn'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (Widget button in buttons)
          Padding(padding: const EdgeInsets.only(bottom: 12), child: button),
      ],
    );
  }
}
