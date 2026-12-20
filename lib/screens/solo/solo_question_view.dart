import 'package:flutter/material.dart';

import '../../providers/solo_game.dart';
import '../voice/answer_label.dart';
import '../voice/voice_bar.dart';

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
    if (_wasCorrect) {
      return 'Correct! +${game.player.answers.last.points} points';
    }
    return 'Wrong, the answer was ${game.currentQuestion.correctAnswer}';
  }

  /// The answers on screen: a 50/50 hides two of them.
  List<String> get _visibleAnswers => game.currentQuestion.answers
      .where((answer) => !game.hiddenAnswers.contains(answer))
      .toList();

  bool get _wasCorrect => game.currentQuestion.isCorrect(game.selectedAnswer);

  /// After answering, the correct answer is highlighted, and a wrong pick
  /// is shown in the error colour. The other answers are greyed out.
  ButtonStyle? _answerStyle(ColorScheme colors, String answer) {
    if (!game.answered) {
      return null;
    }
    if (game.currentQuestion.isCorrect(answer)) {
      return FilledButton.styleFrom(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
      );
    }
    if (answer == game.selectedAnswer) {
      return FilledButton.styleFrom(
        backgroundColor: colors.error,
        foregroundColor: colors.onError,
      );
    }
    return null;
  }

  Widget? _answerIcon(String answer) {
    if (!game.answered) {
      return null;
    }
    if (game.currentQuestion.isCorrect(answer)) {
      return const Icon(Icons.check_circle);
    }
    if (answer == game.selectedAnswer) {
      return const Icon(Icons.cancel);
    }
    return null;
  }

  bool _isHighlighted(String answer) =>
      game.currentQuestion.isCorrect(answer) || answer == game.selectedAnswer;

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
          const SizedBox(height: 12),
          VoiceBar(
            // A new bar for every question reads it, and stops the old one.
            key: ValueKey('voice-${game.currentQuestionIndex}'),
            question: question,
            answers: _visibleAnswers,
            answered: game.answered,
            onAnswer: game.chooseAnswer,
          ),
          const SizedBox(height: 12),
          IgnorePointer(ignoring: game.answered, child: _buildAnswers(context)),
          const SizedBox(height: 12),
          // The lifelines can't be used after answering, so the result
          // takes their place, right under the answers.
          if (game.answered) _buildFeedback(context) else _buildLifelines(),
        ],
      ),
    );
  }

  Widget _buildFeedback(BuildContext context) {
    ColorScheme colors = Theme.of(context).colorScheme;
    bool wrong = !_skipped && !_wasCorrect;

    return Text(
      _feedbackText(),
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
        color: wrong ? colors.error : colors.primary,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _buildLifelines() {
    return Row(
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
    );
  }

  /// One column on phones; a 2x2 grid in landscape or on wide screens.
  Widget _buildAnswers(BuildContext context) {
    ColorScheme colors = Theme.of(context).colorScheme;
    List<String> answers = _visibleAnswers;
    bool useGrid =
        MediaQuery.orientationOf(context) == Orientation.landscape ||
        MediaQuery.sizeOf(context).width >= 600;

    List<Widget> buttons = [
      for (int i = 0; i < answers.length; i++)
        FilledButton.tonalIcon(
          style: _answerStyle(colors, answers[i]),
          onPressed: game.answered && !_isHighlighted(answers[i])
              ? null
              : () => game.chooseAnswer(answers[i]),
          icon: _answerIcon(answers[i]),
          label: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: AnswerLabel(index: i, answer: answers[i]),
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
