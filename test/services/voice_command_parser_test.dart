import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/voice_command.dart';
import 'package:quiz_arena/services/voice_command_parser.dart';

void main() {
  group('VoiceCommandParser', () {
    final cases = <String, VoiceCommand>{
      'solo': VoiceCommand.solo,
      'start solo game': VoiceCommand.solo,
      'Play solo!': VoiceCommand.solo,
      'pass and play': VoiceCommand.passAndPlay,
      'open pass and play': VoiceCommand.passAndPlay,
      'challenges': VoiceCommand.challenges,
      'challenge a friend': VoiceCommand.challenges,
      'daily challenge': VoiceCommand.dailyChallenge,
      'play the daily challenge': VoiceCommand.dailyChallenge,
      'packs': VoiceCommand.packs,
      'custom packs': VoiceCommand.packs,
      'leaderboard': VoiceCommand.leaderboard,
      'please open the leaderboard': VoiceCommand.leaderboard,
      'rankings': VoiceCommand.leaderboard,
      'history': VoiceCommand.history,
      'show my stats': VoiceCommand.history,
      'my profile': VoiceCommand.profile,
      'settings': VoiceCommand.settings,
      'open settings': VoiceCommand.settings,
      'go home': VoiceCommand.home,
      'main menu': VoiceCommand.home,
      'go back': VoiceCommand.back,
      'back': VoiceCommand.back,
      'dark mode': VoiceCommand.darkMode,
      'switch to dark mode': VoiceCommand.darkMode,
      'light mode': VoiceCommand.lightMode,
    };
    cases.forEach((heard, command) {
      test('"$heard" is $command', () {
        expect(VoiceCommandParser.parse(heard), command);
      });
    });

    test('is not case sensitive', () {
      expect(VoiceCommandParser.parse('LEADERBOARD'), VoiceCommand.leaderboard);
    });

    test('does not match part of a word', () {
      // "daily" must not read as "day" (light mode).
      expect(VoiceCommandParser.parse('daily'), VoiceCommand.dailyChallenge);
      expect(VoiceCommandParser.parse('backpack'), isNull);
    });

    test('words that are not a command are null', () {
      expect(VoiceCommandParser.parse('what is the weather'), isNull);
      expect(VoiceCommandParser.parse(''), isNull);
      expect(VoiceCommandParser.parse('   '), isNull);
    });

    test('two different requests at once are not understood', () {
      expect(VoiceCommandParser.parse('solo and leaderboard'), isNull);
      expect(VoiceCommandParser.parse('dark mode settings'), isNull);
    });

    test('"back to home" goes home', () {
      expect(VoiceCommandParser.parse('back to home'), VoiceCommand.home);
    });
  });
}
