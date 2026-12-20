import '../models/voice_command.dart';

/// Turns a spoken phrase into a [VoiceCommand], or null when it is not one.
/// It looks for key words, so "please open the leaderboard" and
/// "leaderboard" both work. If the phrase asks for two different things,
/// it is not understood, so nothing happens by mistake.
class VoiceCommandParser {
  const VoiceCommandParser._();

  /// Words that point to a command. Checked as whole words.
  static const Map<VoiceCommand, List<String>> _keywords = {
    VoiceCommand.dailyChallenge: ['daily'],
    VoiceCommand.solo: ['solo', 'single'],
    VoiceCommand.passAndPlay: ['pass', 'multiplayer'],
    VoiceCommand.challenges: ['challenge', 'challenges', 'friend', 'friends'],
    VoiceCommand.packs: ['pack', 'packs'],
    VoiceCommand.leaderboard: [
      'leaderboard',
      'leaderboards',
      'ranking',
      'rankings',
    ],
    VoiceCommand.history: ['history', 'stats', 'statistics'],
    VoiceCommand.profile: ['profile', 'account'],
    VoiceCommand.settings: ['settings', 'setting', 'preferences'],
    VoiceCommand.home: ['home', 'menu'],
    VoiceCommand.darkMode: ['dark', 'night'],
    VoiceCommand.lightMode: ['light', 'bright', 'day'],
  };

  static VoiceCommand? parse(String transcript) {
    List<String> words = transcript
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z ]'), ' ')
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    if (words.isEmpty) {
      return null;
    }

    Set<VoiceCommand> found = {};
    _keywords.forEach((command, keywords) {
      if (keywords.any(words.contains)) {
        found.add(command);
      }
    });

    // "daily challenge" says "challenge" too, but it means the daily one.
    if (found.contains(VoiceCommand.dailyChallenge)) {
      found.remove(VoiceCommand.challenges);
    }
    // "dark mode" is the only phrase where light/dark words are a command.
    if (found.length == 1) {
      return found.first;
    }
    if (found.isEmpty && words.contains('back')) {
      return VoiceCommand.back;
    }
    return null;
  }
}
