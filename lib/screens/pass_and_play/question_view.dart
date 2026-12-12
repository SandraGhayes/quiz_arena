import 'package:flutter/material.dart';

import '../../models/question.dart';

class QuestionView extends StatelessWidget {
  final String playerName;
  final Question question;
  final int questionNumber;
  final int totalQuestions;
  final int timeLimitSeconds;
  final int secondsLeft;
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

  ButtonStyle? _answerStyle(BuildContext context, String answer) {
    if (!answered || answer != selectedAnswer) {
      return null;
    }
    Color color = question.isCorrect(answer)
        ? Colors.green.shade600
        : Theme.of(context).colorScheme.error;
    return FilledButton.styleFrom(
      backgroundColor: color,
      foregroundColor: Colors.white,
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
              Text(
                'Question $questionNumber of $totalQuestions',
                style: textTheme.titleSmall,
              ),
            ],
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
          const SizedBox(height: 24),
          IgnorePointer(
            ignoring: answered,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: question.answers.map((answer) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: FilledButton.tonal(
                    style: _answerStyle(context, answer),
                    onPressed: () => onAnswer(answer),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(answer, textAlign: TextAlign.center),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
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
}
