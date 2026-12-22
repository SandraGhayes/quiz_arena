import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/models/app_settings.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/models/voice_command.dart';
import 'package:quiz_arena/providers/voice_provider.dart';

import '../helpers/voice_fakes.dart';

void main() {
  late FakeTts tts;
  late FakeSpeech speech;
  late AppSettings settings;

  final question = Question(
    text: 'What is the capital of France',
    category: 'Geography',
    difficulty: 'easy',
    correctAnswer: 'Paris',
    incorrectAnswers: ['London', 'Berlin', 'Madrid'],
  );
  const answers = ['Paris', 'London', 'Berlin', 'Madrid'];

  VoiceProvider make() =>
      VoiceProvider(tts: tts, speech: speech, settings: () => settings);

  setUp(() {
    tts = FakeTts();
    speech = FakeSpeech();
    settings = const AppSettings(readAloud: true);
  });

  group('spokenText', () {
    test('reads the question, then every answer with its letter', () {
      expect(
        VoiceProvider.spokenText(question, answers),
        'What is the capital of France. A: Paris. B: London. '
        'C: Berlin. D: Madrid.',
      );
    });

    test('does not add a full stop after a question mark', () {
      final q = Question(
        text: 'Is the sky blue?',
        category: 'Science',
        difficulty: 'easy',
        correctAnswer: 'True',
        incorrectAnswers: ['False'],
      );

      expect(
        VoiceProvider.spokenText(q, ['True', 'False']),
        'Is the sky blue? A: True. B: False.',
      );
    });

    test('letters follow the answers that are shown', () {
      expect(
        VoiceProvider.spokenText(question, ['Paris', 'Madrid']),
        contains('B: Madrid.'),
      );
    });
  });

  group('readQuestion', () {
    test('reads when read aloud is on', () async {
      final voice = make();

      await voice.readQuestion(question, answers);

      expect(tts.spoken, hasLength(1));
      expect(tts.spoken.single, startsWith('What is the capital'));
      expect(voice.state, VoiceState.idle);
    });

    test('stays silent when read aloud is off', () async {
      settings = const AppSettings(readAloud: false);
      final voice = make();

      await voice.readQuestion(question, answers);

      expect(tts.spoken, isEmpty);
    });

    test('the speaker button reads even when read aloud is off', () async {
      settings = const AppSettings(readAloud: false);
      final voice = make();

      await voice.readQuestion(question, answers, force: true);

      expect(tts.spoken, hasLength(1));
    });

    test('uses the speech rate from the settings', () async {
      settings = const AppSettings(readAloud: true, speechRate: 0.8);
      final voice = make();

      await voice.readQuestion(question, answers);

      expect(tts.rates.single, 0.8);
    });

    test('is speaking while the reading goes on', () async {
      tts.holdSpeech = true;
      final voice = make();

      final reading = voice.readQuestion(question, answers);
      await Future<void>.delayed(Duration.zero);
      expect(voice.state, VoiceState.speaking);

      tts.finishSpeech();
      await reading;
      expect(voice.state, VoiceState.idle);
    });

    test('says so when the phone has no voice', () async {
      tts.hasVoice = false;
      final voice = make();

      await voice.readQuestion(question, answers);

      expect(voice.message, contains('not available'));
      expect(voice.state, VoiceState.idle);
    });

    test('a new question replaces the one being read', () async {
      tts.holdSpeech = true;
      final voice = make();

      final first = voice.readQuestion(question, answers);
      await Future<void>.delayed(Duration.zero);
      final second = voice.readQuestion(question, ['Paris', 'Madrid']);
      await Future<void>.delayed(Duration.zero);

      // The first reading was stopped, and its end must not hide the
      // second one that is still going.
      await first;
      expect(voice.state, VoiceState.speaking);
      tts.finishSpeech();
      await second;
      expect(voice.state, VoiceState.idle);
      expect(tts.spoken, hasLength(2));
    });
  });

  group('listenForAnswer', () {
    test('gives the position of the answer that was said', () async {
      speech.heard = 'option B';
      final voice = make();

      expect(await voice.listenForAnswer(answers), 1);
      expect(voice.state, VoiceState.idle);
      expect(voice.message, isNull);
    });

    test('understands the text of the answer', () async {
      speech.heard = 'I think it is Berlin';
      final voice = make();

      expect(await voice.listenForAnswer(answers), 2);
    });

    test('stops reading before it listens', () async {
      tts.holdSpeech = true;
      final voice = make();
      final reading = voice.readQuestion(question, answers);
      await Future<void>.delayed(Duration.zero);
      speech.heard = 'option A';

      final index = await voice.listenForAnswer(answers);
      await reading;

      expect(tts.isSpeaking, isFalse);
      expect(index, 0);
    });

    test('is listening while the microphone is open', () async {
      speech.holdListening = true;
      final voice = make();

      final listening = voice.listenForAnswer(answers);
      await Future<void>.delayed(Duration.zero);
      expect(voice.state, VoiceState.listening);

      speech.finishListening('option C');
      expect(await listening, 2);
      expect(voice.state, VoiceState.idle);
    });

    test('says so when nothing was heard', () async {
      speech.heard = null;
      final voice = make();

      expect(await voice.listenForAnswer(answers), isNull);
      expect(voice.message, contains("didn't hear"));
      expect(voice.state, VoiceState.idle);
    });

    test('shows what was heard when it is not an answer', () async {
      speech.heard = 'banana';
      final voice = make();

      expect(await voice.listenForAnswer(answers), isNull);
      expect(voice.message, contains('banana'));
    });

    test('explains a missing microphone permission', () async {
      speech.ready = false;
      final voice = make();

      expect(await voice.listenForAnswer(answers), isNull);
      expect(voice.message, contains('microphone'));
      expect(speech.listens, 0);
      expect(voice.state, VoiceState.idle);
    });

    test('a second press while listening does nothing', () async {
      speech.holdListening = true;
      final voice = make();

      final first = voice.listenForAnswer(answers);
      await Future<void>.delayed(Duration.zero);
      final second = await voice.listenForAnswer(answers);

      expect(second, isNull);
      expect(speech.listens, 1);
      speech.finishListening('option A');
      expect(await first, 0);
    });

    test('a new listening clears the old message', () async {
      speech.heard = 'banana';
      final voice = make();
      await voice.listenForAnswer(answers);
      expect(voice.message, isNotNull);

      speech.heard = 'option A';
      await voice.listenForAnswer(answers);

      expect(voice.message, isNull);
    });
  });

  group('listenForCommand', () {
    test('understands a command', () async {
      speech.heard = 'open the leaderboard';
      final voice = make();

      expect(await voice.listenForCommand(), VoiceCommand.leaderboard);
    });

    test('says so when it is not a command', () async {
      speech.heard = 'what is the weather';
      final voice = make();

      expect(await voice.listenForCommand(), isNull);
      expect(voice.message, contains('weather'));
    });
  });

  group('stop', () {
    test('stops a reading that is going on', () async {
      tts.holdSpeech = true;
      final voice = make();
      final reading = voice.readQuestion(question, answers);
      await Future<void>.delayed(Duration.zero);

      await voice.stop();
      await reading;

      expect(voice.state, VoiceState.idle);
      expect(tts.isSpeaking, isFalse);
    });

    test('stops a listening that is going on and gives no answer', () async {
      speech.holdListening = true;
      final voice = make();
      final listening = voice.listenForAnswer(answers);
      await Future<void>.delayed(Duration.zero);

      await voice.stop();

      expect(await listening, isNull);
      expect(voice.state, VoiceState.idle);
    });

    test('can be called when nothing is going on', () async {
      final voice = make();

      await voice.stop();

      expect(voice.state, VoiceState.idle);
    });

    test('a provider disposed while listening does not notify later', () async {
      speech.holdListening = true;
      final voice = make();
      final listening = voice.listenForAnswer(answers);
      await Future<void>.delayed(Duration.zero);

      voice.dispose();
      speech.finishListening('option A');

      expect(await listening, isNull);
    });
  });
}
