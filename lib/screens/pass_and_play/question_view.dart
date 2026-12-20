import 'package:flutter/material.dart';

import '../../models/question.dart';
import '../voice/answer_label.dart';
import '../voice/voice_bar.dart';

/// One question for pass-and-play and friend challenges.
///
/// It only shows what the game provider gives it, so rotating the screen
/// never resets the timer or the answer. After answering, only the chosen
/// answer is coloured: the correct one stays hidden until the results, so
/// the next player on the same phone can't see it.
class QuestionView extends StatelessWidget {
  final String playerName;
  final Question question;
  final int questionNumber;
  final int totalQuestions;
  final int timeLimitSeconds;
  final int secondsLeft;
  final int score;
  final bool answered;
  final String? selectedAnswer;
  final void Function(String answer) onAnswer;

  const QuestionView({
    super.key,
    required this.playerName,
    required this.question,
    required this.questionNumber,
    required this.totalQuestions,
    required this.timeLimitSeconds,
    required this.secondsLeft,
    required this.score,
    required this.answered,
    required this.selectedAnswer,
    required this.onAnswer,
  });

  String _feedbackText() {
    if (selectedAnswer == null) {
      return "Time's up!";
    }
    if (question.isCorrect(selectedAnswer)) {
      return 'Correct!';
    }
    return 'Wrong!';
  }

  ButtonStyle? _answerStyle(ColorScheme colors, String answer) {
    if (!answered || answer != selectedAnswer) {
      return null;
    }
    if (question.isCorrect(answer)) {
      return FilledButton.styleFrom(
        backgroundColor: colors.primaryContainer,
        foregroundColor: colors.onPrimaryContainer,
      );
    }
    return FilledButton.styleFrom(
      backgroundColor: colors.errorContainer,
      foregroundColor: colors.onErrorContainer,
    );
  }

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;
    ColorScheme colors = Theme.of(context).colorScheme;
    bool lowTime = secondsLeft <= 5;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  "$playerName's turn",
                  style: textTheme.titleMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text('$score pts', style: textTheme.titleSmall),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Question $questionNumber of $totalQuestions',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: LinearProgressIndicator(
                  value: secondsLeft / timeLimitSeconds,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                  color: lowTime ? colors.error : colors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${secondsLeft}s',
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
            question: question,
            answers: question.answers,
            answered: answered,
            onAnswer: onAnswer,
          ),
          const SizedBox(height: 12),
          IgnorePointer(ignoring: answered, child: _buildAnswers(context)),
          const SizedBox(height: 12),
          if (answered)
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
    bool useGrid =
        MediaQuery.orientationOf(context) == Orientation.landscape ||
        MediaQuery.sizeOf(context).width >= 600;

    List<Widget> buttons = [
      for (int i = 0; i < question.answers.length; i++)
        FilledButton.tonal(
          style: _answerStyle(colors, question.answers[i]),
          onPressed: () => onAnswer(question.answers[i]),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: AnswerLabel(index: i, answer: question.answers[i]),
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
