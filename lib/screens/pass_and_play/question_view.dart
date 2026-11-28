import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/question.dart';

class QuestionView extends StatefulWidget {
  final String playerName;
  final Question question;
  final int questionNumber;
  final int totalQuestions;
  final int timeLimitSeconds;
  final void Function(String? answer, int timeUsedMs) onAnswered;

  const QuestionView({
    super.key,
    required this.playerName,
    required this.question,
    required this.questionNumber,
    required this.totalQuestions,
    required this.timeLimitSeconds,
    required this.onAnswered,
  });

  @override
  State<QuestionView> createState() => _QuestionViewState();
}

class _QuestionViewState extends State<QuestionView> {
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _timer;
  late int _secondsLeft;
  String? _selectedAnswer;
  bool _answered = false;

  @override
  void initState() {
    super.initState();
    _secondsLeft = widget.timeLimitSeconds;
    _stopwatch.start();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) => _onTick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _onTick() {
    if (_answered) {
      return;
    }
    setState(() {
      _secondsLeft--;
    });
    if (_secondsLeft <= 0) {
      _finish(null);
    }
  }

  void _finish(String? answer) {
    if (_answered) {
      return;
    }
    _timer?.cancel();
    _stopwatch.stop();

    int timeUsedMs = answer == null
        ? widget.timeLimitSeconds * 1000
        : _stopwatch.elapsedMilliseconds;

    setState(() {
      _answered = true;
      _selectedAnswer = answer;
    });

    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) {
        widget.onAnswered(answer, timeUsedMs);
      }
    });
  }

  String _feedbackText() {
    if (_selectedAnswer == null) {
      return "Time's up!";
    }
    if (widget.question.isCorrect(_selectedAnswer)) {
      return 'Correct!';
    }
    return 'Wrong!';
  }

  ButtonStyle? _answerStyle(String answer) {
    if (!_answered || answer != _selectedAnswer) {
      return null;
    }
    Color color = widget.question.isCorrect(answer)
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
    Question question = widget.question;
    bool lowTime = _secondsLeft <= 5;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  "${widget.playerName}'s turn",
                  style: textTheme.titleMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                'Question ${widget.questionNumber} of ${widget.totalQuestions}',
                style: textTheme.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: LinearProgressIndicator(
                  value: _secondsLeft / widget.timeLimitSeconds,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                  color: lowTime ? colors.error : colors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${_secondsLeft}s',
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
            ignoring: _answered,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: question.answers.map((answer) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: FilledButton.tonal(
                    style: _answerStyle(answer),
                    onPressed: () => _finish(answer),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(answer, textAlign: TextAlign.center),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          if (_answered)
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
