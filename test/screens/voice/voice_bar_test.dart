import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/app_settings.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/providers/solo_game.dart';
import 'package:quiz_arena/providers/voice_provider.dart';
import 'package:quiz_arena/screens/solo/solo_question_view.dart';
import 'package:quiz_arena/screens/voice/answer_label.dart';
import 'package:quiz_arena/screens/voice/voice_bar.dart';
import 'package:quiz_arena/services/question_source.dart';

import '../../helpers/voice_fakes.dart';

final _question = Question(
  text: 'What is the capital of France',
  category: 'Geography',
  difficulty: 'easy',
  correctAnswer: 'Paris',
  incorrectAnswers: ['London', 'Berlin', 'Madrid'],
);

class _Source implements QuestionSource {
  @override
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  }) async => [_question];
}

void main() {
  late FakeTts tts;
  late FakeSpeech speech;
  late AppSettings settings;
  late List<String> chosen;
  bool answered = false;

  VoiceProvider makeVoice() =>
      VoiceProvider(tts: tts, speech: speech, settings: () => settings);

  Future<VoiceProvider> pumpBar(
    WidgetTester tester, {
    bool withProvider = true,
  }) async {
    final voice = makeVoice();
    Widget bar = StatefulBuilder(
      builder: (context, setState) => VoiceBar(
        question: _question,
        answers: _question.answers,
        answered: answered,
        onAnswer: (answer) {
          chosen.add(answer);
          setState(() => answered = true);
        },
      ),
    );
    if (withProvider) {
      bar = ChangeNotifierProvider<VoiceProvider>.value(
        value: voice,
        child: bar,
      );
    }
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: bar)));
    await tester.pump();
    return voice;
  }

  setUp(() {
    tts = FakeTts();
    speech = FakeSpeech();
    settings = const AppSettings(readAloud: true, voiceAnswers: true);
    chosen = [];
    answered = false;
  });

  group('VoiceBar', () {
    testWidgets('shows nothing when the app has no voice', (tester) async {
      await pumpBar(tester, withProvider: false);

      expect(find.byKey(const ValueKey('speakButton')), findsNothing);
      expect(find.byKey(const ValueKey('micButton')), findsNothing);
    });

    testWidgets('reads the question by itself when read aloud is on', (
      tester,
    ) async {
      await pumpBar(tester);

      expect(tts.spoken, hasLength(1));
      expect(tts.spoken.single, contains('What is the capital of France'));
      expect(tts.spoken.single, contains('A: '));
    });

    testWidgets('stays silent when read aloud is off', (tester) async {
      settings = const AppSettings(readAloud: false);

      await pumpBar(tester);

      expect(tts.spoken, isEmpty);
    });

    testWidgets('the speaker button reads when read aloud is off', (
      tester,
    ) async {
      settings = const AppSettings(readAloud: false);
      await pumpBar(tester);

      await tester.tap(find.byKey(const ValueKey('speakButton')));
      await tester.pump();

      expect(tts.spoken, hasLength(1));
    });

    testWidgets('the speaker button becomes stop while reading', (
      tester,
    ) async {
      tts.holdSpeech = true;
      final voice = await pumpBar(tester);
      await tester.pump();

      expect(find.byTooltip('Stop reading'), findsOneWidget);

      await tester.tap(find.byTooltip('Stop reading'));
      await tester.pump();
      await tester.pump();

      expect(voice.state, VoiceState.idle);
      expect(find.byTooltip('Read question aloud'), findsOneWidget);
    });

    testWidgets('the microphone chooses the answer that was said', (
      tester,
    ) async {
      await pumpBar(tester);
      final second = _question.answers[1];
      speech.heard = 'option B';

      await tester.tap(find.byKey(const ValueKey('micButton')));
      await tester.pump();
      await tester.pump();

      expect(chosen, [second]);
    });

    testWidgets('the microphone understands the text of an answer', (
      tester,
    ) async {
      await pumpBar(tester);
      speech.heard = 'I think it is Berlin';

      await tester.tap(find.byKey(const ValueKey('micButton')));
      await tester.pump();
      await tester.pump();

      expect(chosen, ['Berlin']);
    });

    testWidgets('shows that it is listening', (tester) async {
      await pumpBar(tester);
      speech.holdListening = true;

      await tester.tap(find.byKey(const ValueKey('micButton')));
      await tester.pump();
      await tester.pump();

      expect(find.textContaining('Listening'), findsOneWidget);
      speech.finishListening('option A');
      await tester.pump();
    });

    testWidgets('an answer that was not understood is not chosen', (
      tester,
    ) async {
      await pumpBar(tester);
      speech.heard = 'banana';

      await tester.tap(find.byKey(const ValueKey('micButton')));
      await tester.pump();
      await tester.pump();

      expect(chosen, isEmpty);
      expect(find.textContaining('banana'), findsOneWidget);
    });

    testWidgets('silence says so and chooses nothing', (tester) async {
      await pumpBar(tester);
      speech.heard = null;

      await tester.tap(find.byKey(const ValueKey('micButton')));
      await tester.pump();
      await tester.pump();

      expect(chosen, isEmpty);
      expect(find.textContaining("didn't hear"), findsOneWidget);
    });

    testWidgets('no microphone button when voice answers are off', (
      tester,
    ) async {
      settings = const AppSettings(readAloud: true, voiceAnswers: false);

      await pumpBar(tester);

      expect(find.byKey(const ValueKey('micButton')), findsNothing);
      expect(find.byKey(const ValueKey('speakButton')), findsOneWidget);
    });

    testWidgets('after the answer both buttons are off', (tester) async {
      await pumpBar(tester);
      speech.heard = 'option A';
      await tester.tap(find.byKey(const ValueKey('micButton')));
      await tester.pump();
      await tester.pump();

      final mic = tester.widget<IconButton>(
        find.byKey(const ValueKey('micButton')),
      );
      final speaker = tester.widget<IconButton>(
        find.byKey(const ValueKey('speakButton')),
      );
      expect(mic.onPressed, isNull);
      expect(speaker.onPressed, isNull);
    });

    testWidgets('answering stops the reading that is still going on', (
      tester,
    ) async {
      tts.holdSpeech = true;
      await pumpBar(tester);
      await tester.pump();
      expect(tts.isSpeaking, isTrue);
      speech.heard = 'option A';
      tts.holdSpeech = false;

      await tester.tap(find.byKey(const ValueKey('micButton')));
      await tester.pump();
      await tester.pump();

      expect(tts.isSpeaking, isFalse);
    });

    testWidgets('leaving the screen stops the reading', (tester) async {
      tts.holdSpeech = true;
      await pumpBar(tester);
      await tester.pump();
      expect(tts.isSpeaking, isTrue);

      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pump();

      expect(tts.isSpeaking, isFalse);
    });

    testWidgets('going to the background stops the reading', (tester) async {
      tts.holdSpeech = true;
      await pumpBar(tester);
      await tester.pump();
      expect(tts.isSpeaking, isTrue);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();

      expect(tts.isSpeaking, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });
  });

  group('on the solo question view', () {
    Future<SoloGame> pumpSolo(WidgetTester tester) async {
      final game = SoloGame(questionSource: _Source(), questionCount: 1);
      await game.start();
      await tester.pump(SoloGame.countdownTime);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<VoiceProvider>.value(value: makeVoice()),
            ChangeNotifierProvider<SoloGame>.value(value: game),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer<SoloGame>(
                builder: (context, game, child) => SoloQuestionView(game: game),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      return game;
    }

    Future<void> end(WidgetTester tester, SoloGame game) async {
      await tester.pumpWidget(const SizedBox());
      game.dispose();
      await tester.pump(SoloGame.feedbackTime);
    }

    testWidgets('every answer starts with its letter', (tester) async {
      final game = await pumpSolo(tester);

      for (final letter in ['A', 'B', 'C', 'D']) {
        expect(find.text(letter), findsOneWidget);
      }
      expect(find.byType(AnswerLabel), findsNWidgets(4));
      await end(tester, game);
    });

    testWidgets('saying the answer plays it in the game', (tester) async {
      final game = await pumpSolo(tester);
      speech.heard = 'Berlin';

      await tester.tap(find.byKey(const ValueKey('micButton')));
      await tester.pump();
      await tester.pump();

      expect(game.selectedAnswer, 'Berlin');
      expect(game.answered, isTrue);
      await end(tester, game);
    });

    testWidgets('after 50/50 the letters follow the answers on screen', (
      tester,
    ) async {
      final game = await pumpSolo(tester);
      game.useFiftyFifty();
      await tester.pump();
      final visible = _question.answers
          .where((answer) => !game.hiddenAnswers.contains(answer))
          .toList();
      expect(visible, hasLength(2));
      speech.heard = 'option B';

      await tester.tap(find.byKey(const ValueKey('micButton')));
      await tester.pump();
      await tester.pump();

      expect(game.selectedAnswer, visible[1]);
      await end(tester, game);
    });

    testWidgets('a hidden answer cannot be chosen by voice', (tester) async {
      final game = await pumpSolo(tester);
      game.useFiftyFifty();
      await tester.pump();
      final hidden = game.hiddenAnswers.first;
      speech.heard = hidden;

      await tester.tap(find.byKey(const ValueKey('micButton')));
      await tester.pump();
      await tester.pump();

      expect(game.answered, isFalse);
      await end(tester, game);
    });

    testWidgets('no letters without a voice provider', (tester) async {
      final game = SoloGame(questionSource: _Source(), questionCount: 1);
      await game.start();
      await tester.pump(SoloGame.countdownTime);
      await tester.pumpWidget(
        ChangeNotifierProvider<SoloGame>.value(
          value: game,
          child: MaterialApp(
            home: Scaffold(
              body: Consumer<SoloGame>(
                builder: (context, game, child) => SoloQuestionView(game: game),
              ),
            ),
          ),
        ),
      );

      expect(find.text('A'), findsNothing);
      expect(find.text('Paris'), findsOneWidget);
      await end(tester, game);
    });
  });
}
