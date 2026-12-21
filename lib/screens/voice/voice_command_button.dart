import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/voice_command.dart';
import '../../providers/voice_provider.dart';

/// A microphone for the app bar: the player says what they want ("solo",
/// "leaderboard", "dark mode") and [onCommand] does it. When the phrase is
/// not understood, a short message says what was heard.
class VoiceCommandButton extends StatelessWidget {
  final void Function(VoiceCommand command) onCommand;

  const VoiceCommandButton({super.key, required this.onCommand});

  Future<void> _listen(BuildContext context, VoiceProvider voice) async {
    // Taken before the wait, so the context is not used across it.
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    VoiceCommand? command = await voice.listenForCommand();
    if (command != null) {
      onCommand(command);
      return;
    }
    String? message = voice.message;
    if (message != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
      voice.clearMessage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final VoiceProvider? voice = Provider.of<VoiceProvider?>(context);
    if (voice == null) {
      return const SizedBox.shrink();
    }
    final bool listening = voice.state == VoiceState.listening;

    return IconButton(
      key: const ValueKey('voiceCommandButton'),
      tooltip: listening ? 'Stop listening' : 'Voice command',
      icon: Icon(listening ? Icons.mic : Icons.mic_none),
      onPressed: listening ? voice.stop : () => _listen(context, voice),
    );
  }
}
