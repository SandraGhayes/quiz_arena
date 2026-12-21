import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/app_settings.dart';
import 'package:quiz_arena/models/daily_challenge.dart';
import 'package:quiz_arena/models/question.dart';
import 'package:quiz_arena/models/trivia_category.dart';
import 'package:quiz_arena/providers/auth_provider.dart';
import 'package:quiz_arena/providers/notification_coordinator.dart';
import 'package:quiz_arena/providers/settings_provider.dart';
import 'package:quiz_arena/providers/solo_game.dart';
import 'package:quiz_arena/providers/voice_provider.dart';
import 'package:quiz_arena/screens/home_screen.dart';
import 'package:quiz_arena/services/api_question_source.dart';
import 'package:quiz_arena/services/daily_challenge_store.dart';
import 'package:quiz_arena/services/play_history_source.dart';
import 'package:quiz_arena/services/question_source.dart';
import 'package:quiz_arena/services/trivia_api.dart';
import 'package:quiz_arena/theme/app_theme.dart';

import '../test/helpers/home_fakes.dart';
import '../test/helpers/member3_fakes.dart';
import '../test/helpers/memory_settings_store.dart';
import '../test/helpers/notification_fakes.dart';
import '../test/helpers/voice_fakes.dart';

// The whole Member 5 journey in one run: the daily reminder is tapped while
// the app is closed, the app opens on the daily challenge, the player
// answers every question by voice, and the challenge is marked as done.
// The notification system, the voice system, the questions and the storage
// are fakes, so no internet, Firebase, microphone or notification
// permission is needed.
//
// Run on a device: flutter test integration_test/daily_voice_notification_test.dart

class _Categories extends ApiQuestionSource {
  _Categories() : super(TriviaApi(Dio()));

  @override
  Future<List<TriviaCategory>> getCategories() async => const [
    TriviaCategory(id: 25, name: 'Art'),
  ];
}

class _Questions implements QuestionSource {
  int? amount;

  @override
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  }) async {
    this.amount = amount;
    return [
      for (int i = 0; i < amount; i++)
        Question(
          text: 'Question $i',
          category: 'Art',
          difficulty: 'easy',
          correctAnswer: 'right$i',
          incorrectAnswers: ['wrong${i}a', 'wrong${i}b', 'wrong${i}c'],
        ),
    ];
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'daily reminder -> daily challenge -> answered by voice -> done',
    (tester) async {
      final settings = SettingsProvider(store: MemorySettingsStore());
      final notifications = FakeNotificationService()..launched = 'daily';
      final coordinator = NotificationCoordinator(
        service: notifications,
        store: MemoryNotificationStateStore(),
        settings: settings,
      );
      final speech = FakeSpeech();
      final store = FakeDailyStore();
      final questions = _Questions();
      // A guest: no friends to challenge, but reminders and voice still work.
      final auth = AuthViewModel(
        authStateChanges: Stream<User?>.value(
          FakeUser(uid: 'bob', isAnonymous: true),
        ),
        userService: FakeUserService(),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthViewModel>.value(value: auth),
            ChangeNotifierProvider<SettingsProvider>.value(value: settings),
            ChangeNotifierProvider<NotificationCoordinator>.value(
              value: coordinator,
            ),
            ChangeNotifierProvider<VoiceProvider>(
              create: (_) => VoiceProvider(
                tts: FakeTts(),
                speech: speech,
                settings: () => const AppSettings(),
              ),
            ),
            Provider<ApiQuestionSource>.value(value: _Categories()),
            Provider<QuestionSource>.value(value: questions),
            Provider<PlayHistorySource>.value(value: FakePlayHistory()),
            Provider<DailyChallengeStore>.value(value: store),
          ],
          child: MaterialApp(theme: AppTheme.light, home: const HomeScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() => coordinator.idle);
      await tester.pumpAndSettle();

      // The tap that started the app opened the daily challenge.
      expect(find.byKey(const ValueKey('startDaily')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('startDaily')));
      await tester.pump();
      await tester.pump(SoloGame.countdownTime);
      expect(questions.amount, DailyChallenge.questionCount);

      // The player says the answer instead of touching it.
      for (int i = 0; i < DailyChallenge.questionCount; i++) {
        expect(find.text('Question $i'), findsOneWidget);
        speech.heard = 'right$i';
        await tester.tap(find.byKey(const ValueKey('micButton')));
        await tester.pump();
        await tester.pump();
        await tester.pump(SoloGame.feedbackTime);
      }

      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Your answers'), findsOneWidget);
      expect(
        store.lastDone['bob'],
        isNotNull,
        reason: 'the daily challenge is done',
      );
    },
  );
}
