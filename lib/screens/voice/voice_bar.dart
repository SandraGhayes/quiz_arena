import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/question.dart';
import '../../providers/voice_provider.dart';
import '../../theme/app_spacing.dart';

/// The speaker and the microphone of one question.
///
///  * Speaker: reads the question and its answers (it also reads by itself
///    when "read questions aloud" is on).
///  * Microphone: the player says "option B" or the answer, and it is chosen.
///
/// Put it on the question screen with a key that changes with every
/// question: a new question then gets a new bar, which reads the new
/// question and stops the old one.
class VoiceBar extends StatefulWidget {
  final Question question;

  /// The answers the player can choose now, in the order on screen.
  final List<String> answers;

  /// True after the answer is chosen or the time is up.
  final bool answered;

  final void Function(String answer) onAnswer;

  const VoiceBar({
    super.key,
    required this.question,
    required this.answers,
    required this.answered,
    required this.onAnswer,
  });

  @override
  State<VoiceBar> createState() => _VoiceBarState();
}

class _VoiceBarState extends State<VoiceBar> with WidgetsBindingObserver {
  VoiceProvider? _voice;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Not while the first frame is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) => _readAutomatically());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _voice = Provider.of<VoiceProvider?>(context, listen: false);
  }

  void _readAutomatically() {
    if (!mounted || widget.answered) {
      return;
    }
    _voice?.readQuestion(widget.question, widget.answers);
  }

  @override
  void didUpdateWidget(VoiceBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The answer is in (or the time is up): nothing more to read or hear.
    if (!oldWidget.answered && widget.answered) {
      _stopLater();
    }
  }

  /// Stopping tells the screens to rebuild, which is not allowed while the
  /// tree is being built or taken apart, so it waits a moment.
  void _stopLater() {
    VoiceProvider? voice = _voice;
    if (voice != null) {
      scheduleMicrotask(voice.stop);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _voice?.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopLater();
    super.dispose();
  }

  Future<void> _answerByVoice(VoiceProvider voice) async {
    int? index = await voice.listenForAnswer(widget.answers);
    if (index == null || !mounted || widget.answered) {
      return;
    }
    widget.onAnswer(widget.answers[index]);
  }

  @override
  Widget build(BuildContext context) {
    final VoiceProvider? voice = Provider.of<VoiceProvider?>(context);
    if (voice == null) {
      return const SizedBox.shrink();
    }

    final ThemeData theme = Theme.of(context);
    final AppSpacing spacing = context.spacing;
    final bool speaking = voice.state == VoiceState.speaking;
    final bool listening = voice.state == VoiceState.listening;
    final bool canAnswer = voice.settings.voiceAnswers && !widget.answered;

    String? status = listening
        ? 'Listening... say "option B" or the answer'
        : voice.message;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filledTonal(
              key: const ValueKey('speakButton'),
              tooltip: speaking ? 'Stop reading' : 'Read question aloud',
              onPressed: widget.answered
                  ? null
                  : speaking
                  ? voice.stop
                  : () => voice.readQuestion(
                      widget.question,
                      widget.answers,
                      force: true,
                    ),
              icon: Icon(speaking ? Icons.stop : Icons.volume_up),
            ),
            if (voice.settings.voiceAnswers) ...[
              SizedBox(width: spacing.md),
              IconButton.filled(
                key: const ValueKey('micButton'),
                tooltip: listening ? 'Stop listening' : 'Answer by voice',
                onPressed: !canAnswer
                    ? null
                    : listening
                    ? voice.stop
                    : () => _answerByVoice(voice),
                icon: Icon(listening ? Icons.mic : Icons.mic_none),
              ),
            ],
          ],
        ),
        if (status != null)
          Padding(
            padding: EdgeInsets.only(top: spacing.sm),
            child: Text(
              status,
              key: const ValueKey('voiceStatus'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: listening
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}
