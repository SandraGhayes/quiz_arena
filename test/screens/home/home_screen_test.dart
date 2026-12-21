import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/daily_challenge.dart';
import 'package:quiz_arena/models/trivia_category.dart';
import 'package:quiz_arena/screens/home/home_tab.dart';
import 'package:quiz_arena/screens/home/shell_tab.dart';
import 'package:quiz_arena/services/api_question_source.dart';
import 'package:quiz_arena/services/trivia_api.dart';
import 'package:quiz_arena/screens/home/daily_challenge_card.dart';
import 'package:quiz_arena/screens/home/mode_card.dart';
import 'package:quiz_arena/screens/home/streak_card.dart';
import 'package:quiz_arena/screens/home_screen.dart';
import 'package:quiz_arena/screens/pass_and_play/pass_and_play_setup_screen.dart';
import 'package:quiz_arena/screens/settings/settings_screen.dart';
import 'package:quiz_arena/screens/solo/game_setup_screen.dart';
import 'package:quiz_arena/services/daily_challenge_store.dart';
import 'package:quiz_arena/services/play_history_source.dart';
import 'package:quiz_arena/providers/settings_provider.dart';
import 'package:quiz_arena/providers/voice_provider.dart';
import 'package:quiz_arena/models/app_settings.dart';
import 'package:quiz_arena/theme/app_theme.dart';

import '../../helpers/home_fakes.dart';
import '../../helpers/memory_settings_store.dart';
import '../../helpers/voice_fakes.dart';

/// A category list with nothing in it, so no network is needed.
class _NoCategories extends ApiQuestionSource {
  _NoCategories() : super(TriviaApi(Dio()));

  @override
  Future<List<TriviaCategory>> getCategories() async => const [];
}

const _phone = Size(400, 800);
const _tablet = Size(1000, 700);
const _phoneLandscape = Size(800, 360);

void _resize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<SettingsProvider> _pump(
  WidgetTester tester, {
  FakePlayHistory? history,
  FakeDailyStore? store,
  FakeSpeech? speech,
}) async {
  final settings = SettingsProvider(store: MemorySettingsStore());
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        if (speech != null)
          ChangeNotifierProvider<VoiceProvider>(
            create: (_) => VoiceProvider(
              tts: FakeTts(),
              speech: speech,
              settings: () => const AppSettings(),
            ),
          ),
        Provider<ApiQuestionSource>.value(value: _NoCategories()),
        Provider<PlayHistorySource>.value(value: history ?? FakePlayHistory()),
        Provider<DailyChallengeStore>.value(value: store ?? FakeDailyStore()),
        ChangeNotifierProvider<SettingsProvider>.value(value: settings),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        home: const HomeScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return settings;
}

Future<void> _say(WidgetTester tester, FakeSpeech speech, String words) async {
  speech.heard = words;
  await tester.tap(find.byKey(const ValueKey('voiceCommandButton')));
  await tester.pumpAndSettle();
}

void main() {
  group('layouts', () {
    testWidgets('a phone gets a bottom bar and no rail', (tester) async {
      _resize(tester, _phone);

      await _pump(tester);

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a tablet gets a side rail and no bar', (tester) async {
      _resize(tester, _tablet);

      await _pump(tester);

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a phone in landscape gets the rail too', (tester) async {
      _resize(tester, _phoneLandscape);

      await _pump(tester);

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('on a tablet the streak sits beside the game modes', (
      tester,
    ) async {
      _resize(tester, _tablet);
      await _pump(tester);

      final streak = tester.getTopRight(find.byType(StreakCard)).dx;
      final firstMode = tester.getTopLeft(find.byType(ModeCard).first).dx;

      expect(firstMode, greaterThan(streak));
    });

    testWidgets('on a phone the game modes are below the streak', (
      tester,
    ) async {
      _resize(tester, _phone);
      await _pump(tester);

      final streak = tester.getBottomLeft(find.byType(StreakCard)).dy;
      final daily = tester.getBottomLeft(find.byType(DailyChallengeCard)).dy;
      final firstMode = tester.getTopLeft(find.byType(ModeCard).first).dy;

      expect(daily, greaterThan(streak));
      expect(firstMode, greaterThan(daily));
    });

    testWidgets('the four tabs are named', (tester) async {
      _resize(tester, _phone);
      await _pump(tester);

      for (final label in ['Home', 'Leaderboards', 'History', 'Profile']) {
        expect(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text(label),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('large text does not overflow the cards', (tester) async {
      _resize(tester, _phone);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearAllTestValues);

      await _pump(tester);

      expect(tester.takeException(), isNull);
    });

    testWidgets('a small phone does not overflow', (tester) async {
      _resize(tester, const Size(320, 568));

      await _pump(tester);

      expect(tester.takeException(), isNull);
    });
  });

  group('content', () {
    testWidgets('shows the four ways to play', (tester) async {
      _resize(tester, _phone);
      await _pump(tester);
      await tester.scrollUntilVisible(
        find.text('Custom packs'),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      for (final title in [
        'Solo',
        'Pass & Play',
        'Challenge a friend',
        'Custom packs',
      ]) {
        expect(find.text(title), findsOneWidget);
      }
    });

    testWidgets('a player without a profile is greeted as Guest', (
      tester,
    ) async {
      _resize(tester, _phone);
      await _pump(tester);

      expect(find.text('Hello, Guest'), findsOneWidget);
    });

    testWidgets('shows the streak from the play history', (tester) async {
      _resize(tester, _phone);
      final now = DateTime.now();
      final history = FakePlayHistory([
        now,
        now.subtract(const Duration(days: 1)),
        now.subtract(const Duration(days: 2)),
      ]);

      await _pump(tester, history: history);

      expect(find.text('3'), findsOneWidget);
      expect(find.text('day streak'), findsOneWidget);
    });

    testWidgets('no games means a prompt to start a streak', (tester) async {
      _resize(tester, _phone);

      await _pump(tester);

      expect(find.text('Play today to start a streak.'), findsOneWidget);
    });

    testWidgets('yesterday\'s streak asks to play today', (tester) async {
      _resize(tester, _phone);
      final history = FakePlayHistory([
        DateTime.now().subtract(const Duration(days: 1)),
      ]);

      await _pump(tester, history: history);

      expect(find.text('Play today to keep it going.'), findsOneWidget);
    });

    testWidgets('an unreadable history says so instead of showing 0', (
      tester,
    ) async {
      _resize(tester, _phone);

      await _pump(tester, history: FakePlayHistory()..fail = true);

      expect(find.text('Your streak could not be loaded.'), findsOneWidget);
    });

    testWidgets('an open daily challenge offers Play', (tester) async {
      _resize(tester, _phone);

      await _pump(tester);

      expect(find.byKey(const ValueKey('playDaily')), findsOneWidget);
      expect(find.text('10', findRichText: false), findsNothing);
      expect(
        find.textContaining('${DailyChallenge.questionCount} questions'),
        findsOneWidget,
      );
    });

    testWidgets('a finished daily challenge is shown as done', (tester) async {
      _resize(tester, _phone);
      final store = FakeDailyStore();
      final today = DailyChallenge.forDay(DateTime.now(), const []);
      store.lastDone[''] = today.dayKey;

      await _pump(tester, store: store);

      expect(find.text('Daily challenge done'), findsOneWidget);
    });
  });

  group('navigation', () {
    testWidgets('Play on the daily card opens the daily challenge', (
      tester,
    ) async {
      _resize(tester, _phone);
      await _pump(tester);

      await tester.tap(find.byKey(const ValueKey('playDaily')));
      await tester.pumpAndSettle();

      expect(find.byType(GameSetupScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('startDaily')), findsOneWidget);
    });

    testWidgets('Pass & Play opens its setup screen', (tester) async {
      _resize(tester, _phone);
      await _pump(tester);
      await tester.scrollUntilVisible(
        find.text('Pass & Play'),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      await tester.tap(find.text('Pass & Play'));
      await tester.pumpAndSettle();

      expect(find.byType(PassAndPlaySetupScreen), findsOneWidget);
    });

    testWidgets('the settings icon opens Settings and back returns', (
      tester,
    ) async {
      _resize(tester, _phone);
      await _pump(tester);

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsNothing);
      expect(find.text('Daily challenge'), findsOneWidget);
    });

    testWidgets('coming back from a screen reads the streak again', (
      tester,
    ) async {
      _resize(tester, _phone);
      final history = FakePlayHistory();
      await _pump(tester, history: history);
      expect(history.reads, 1);

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      history.times = [DateTime.now()];
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(history.reads, 2);
      expect(find.text('1'), findsOneWidget);
    });
  });

  group('rotation', () {
    testWidgets('rotating keeps the home tab and does not reload it', (
      tester,
    ) async {
      _resize(tester, _phone);
      final history = FakePlayHistory();
      await _pump(tester, history: history);
      expect(find.byType(NavigationBar), findsOneWidget);

      _resize(tester, const Size(800, 400));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(history.reads, 1);
      expect(find.text('Daily challenge'), findsOneWidget);
    });
  });

  group('voice commands', () {
    testWidgets('no microphone without a voice provider', (tester) async {
      _resize(tester, _phone);
      await _pump(tester);

      expect(find.byKey(const ValueKey('voiceCommandButton')), findsNothing);
    });

    testWidgets('"solo" opens the solo setup', (tester) async {
      _resize(tester, _phone);
      final speech = FakeSpeech();
      await _pump(tester, speech: speech);

      await _say(tester, speech, 'start solo game');

      expect(find.byType(GameSetupScreen), findsOneWidget);
    });

    testWidgets('"pass and play" opens its setup', (tester) async {
      _resize(tester, _phone);
      final speech = FakeSpeech();
      await _pump(tester, speech: speech);

      await _say(tester, speech, 'pass and play');

      expect(find.byType(PassAndPlaySetupScreen), findsOneWidget);
    });

    testWidgets('"settings" opens Settings', (tester) async {
      _resize(tester, _phone);
      final speech = FakeSpeech();
      await _pump(tester, speech: speech);

      await _say(tester, speech, 'open settings');

      expect(find.byType(SettingsScreen), findsOneWidget);
    });

    testWidgets('"daily challenge" opens the daily setup', (tester) async {
      _resize(tester, _phone);
      final speech = FakeSpeech();
      await _pump(tester, speech: speech);

      await _say(tester, speech, 'daily challenge');

      expect(find.byKey(const ValueKey('startDaily')), findsOneWidget);
    });

    testWidgets('a done daily challenge says so instead of opening', (
      tester,
    ) async {
      _resize(tester, _phone);
      final speech = FakeSpeech();
      final store = FakeDailyStore();
      store.lastDone[''] = DailyChallenge.forDay(
        DateTime.now(),
        const [],
      ).dayKey;
      await _pump(tester, speech: speech, store: store);

      await _say(tester, speech, 'daily challenge');

      expect(find.byKey(const ValueKey('startDaily')), findsNothing);
      expect(find.textContaining('Come back tomorrow'), findsWidgets);
    });

    testWidgets('tab commands ask the shell for the right tab', (tester) async {
      _resize(tester, _phone);
      final speech = FakeSpeech();
      final tabs = <ShellTab>[];
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<VoiceProvider>(
              create: (_) => VoiceProvider(
                tts: FakeTts(),
                speech: speech,
                settings: () => const AppSettings(),
              ),
            ),
            Provider<ApiQuestionSource>.value(value: _NoCategories()),
            Provider<PlayHistorySource>.value(value: FakePlayHistory()),
            Provider<DailyChallengeStore>.value(value: FakeDailyStore()),
          ],
          child: MaterialApp(home: HomeTab(onSelectTab: tabs.add)),
        ),
      );
      await tester.pumpAndSettle();

      await _say(tester, speech, 'leaderboard');
      await _say(tester, speech, 'show my stats');
      await _say(tester, speech, 'my profile');
      await _say(tester, speech, 'go home');

      expect(tabs, [
        ShellTab.leaderboards,
        ShellTab.history,
        ShellTab.profile,
        ShellTab.home,
      ]);
    });

    testWidgets('"dark mode" changes the saved theme', (tester) async {
      _resize(tester, _phone);
      final speech = FakeSpeech();
      final settings = await _pump(tester, speech: speech);

      await _say(tester, speech, 'dark mode');

      expect(settings.themeMode, ThemeMode.dark);
    });

    testWidgets('a phrase that is not a command shows what was heard', (
      tester,
    ) async {
      _resize(tester, _phone);
      final speech = FakeSpeech();
      await _pump(tester, speech: speech);

      await _say(tester, speech, 'what is the weather');

      expect(find.textContaining('weather'), findsOneWidget);
      expect(find.byType(GameSetupScreen), findsNothing);
    });

    testWidgets('nothing heard shows a message and changes nothing', (
      tester,
    ) async {
      _resize(tester, _phone);
      final speech = FakeSpeech();
      await _pump(tester, speech: speech);
      speech.heard = null;

      await tester.tap(find.byKey(const ValueKey('voiceCommandButton')));
      await tester.pumpAndSettle();

      expect(find.textContaining("didn't hear"), findsOneWidget);
    });
  });
}
