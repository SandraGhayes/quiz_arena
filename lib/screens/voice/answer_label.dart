import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/voice_provider.dart';
import '../../theme/app_spacing.dart';

/// The text of one answer button. When voice is on, it starts with the
/// letter the player can say ("A", "B"...), the same letter that is read
/// aloud with the answer.
class AnswerLabel extends StatelessWidget {
  final int index;
  final String answer;

  const AnswerLabel({super.key, required this.index, required this.answer});

  @override
  Widget build(BuildContext context) {
    final VoiceProvider? voice = Provider.of<VoiceProvider?>(context);
    final bool showLetter =
        voice != null &&
        (voice.settings.voiceAnswers || voice.settings.readAloud);
    if (!showLetter) {
      return Text(answer, textAlign: TextAlign.center);
    }

    final ThemeData theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          String.fromCharCode(65 + index),
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        SizedBox(width: context.spacing.md),
        Flexible(child: Text(answer, textAlign: TextAlign.center)),
      ],
    );
  }
}
