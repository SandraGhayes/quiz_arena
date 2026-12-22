import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/challenges_provider.dart';
import 'providers/notification_coordinator.dart';
import 'providers/profile_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/voice_provider.dart';
import 'screens/firebase_error_screen.dart';
import 'screens/home_screen.dart';
import 'screens/user_account/complete_profile_screen.dart';
import 'screens/user_account/login_screen.dart';
import 'screens/user_account/splash_screen.dart';
import 'services/api/api_client.dart';
import 'services/api_question_source.dart';
import 'services/cached_question_source.dart';
import 'services/category_cache.dart';
import 'services/challenge_attempt_store.dart';
import 'services/database_key.dart';
import 'services/database_lifecycle.dart';
import 'services/local_database.dart';
import 'services/question_cache.dart';
import 'services/notification_service.dart';
import 'services/notification_state_store.dart';
import 'services/pack_repository.dart';
import 'services/pack_sharing.dart';
import 'services/pending_score_store.dart';
import 'services/player_store.dart';
import 'services/question_source.dart';
import 'services/score_sync.dart';
import 'services/settings_store.dart';
import 'services/solo_result_saver.dart';
import 'services/speech_service.dart';
import 'services/sound_service.dart';
import 'services/switchable_sound_service.dart';
import 'services/tts_service.dart';
import 'services/shared_pack_store.dart';
import 'services/trivia_api.dart';
import 'services/user_service.dart';
import 'theme/app_theme.dart';
import 'theme/soft_stretch.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Read before the first frame, so the saved theme is there from the start.
  SettingsProvider settings = await SettingsProvider.load(
    PreferencesSettingsStore(),
  );

  DatabaseKey databaseKey = DatabaseKey(SecureSecretStore());
  LocalDatabase localDatabase = LocalDatabase(
    password: () => databaseKey.value,
  );
  DatabaseLifecycle(localDatabase.close).start();
  localDatabase.database.then(
    (_) {},
    onError: (Object error) {
      debugPrint('Local database could not be opened: $error');
    },
  );

  // One instance: used by the cached source below, and read by the setup
  // screens for the category list.
  ApiQuestionSource apiQuestionSource = ApiQuestionSource(
    TriviaApi(ApiClient.create()),
    categoryCache: CategoryCache(() => localDatabase.database),
  );

  PackRepository packRepository = PackRepository(() => localDatabase.database);
  PackSharing packSharing = PackSharing(
    packs: packRepository,
    store: FirestoreSharedPackStore(),
    nicknameOf: (uid) async => (await UserService().getUser(uid))?.nickname,
  );

  PendingScoreStore pendingScores = PendingScoreStore(
    () => localDatabase.database,
  );
  ScoreSync scoreSync = ScoreSync(
    store: pendingScores,
    createUploader: FirestoreSoloResultSaver.new,
    canUpload: (uid) {
      final user = FirebaseAuth.instance.currentUser;
      return user != null && !user.isAnonymous && user.uid == uid;
    },
  );

  ChallengeAttemptStore challengeAttempts = ChallengeAttemptStore(
    () => localDatabase.database,
  );

  PlayerStore playerStore = PlayerStore(() => localDatabase.database);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>.value(value: settings),
        Provider<PendingScoreStore>.value(value: pendingScores),
        Provider<ChallengeAttemptStore>.value(value: challengeAttempts),
        Provider<PlayerStore>.value(value: playerStore),
        Provider<PackRepository>.value(value: packRepository),
        Provider<PackSharing>.value(value: packSharing),
        Provider<ScoreSync>.value(value: scoreSync),
        Provider<LocalDatabase>.value(value: localDatabase),
        Provider<SoundService>(
          create: (context) => SwitchableSoundService(
            AssetSoundService(),
            enabled: () => settings.settings.soundEffects,
          ),
          dispose: (context, sounds) => sounds.dispose(),
        ),
        ChangeNotifierProvider<NotificationCoordinator>(
          create: (context) => NotificationCoordinator(
            service: LocalNotificationService(),
            store: PreferencesNotificationStateStore(),
            settings: settings,
          ),
        ),
        ChangeNotifierProvider<VoiceProvider>(
          create: (context) => VoiceProvider(
            tts: FlutterTtsService(),
            speech: SpeechToTextService(),
            settings: () => settings.settings,
          ),
        ),
        Provider<ApiQuestionSource>.value(value: apiQuestionSource),
        Provider<QuestionSource>.value(
          value: CachedQuestionSource(
            inner: apiQuestionSource,
            cache: QuestionCache(() => localDatabase.database),
          ),
        ),
      ],
      child: QuizArenaApp(
        initializeFirebase: () async {
          await _initializeFirebase();
          scoreSync.start(Connectivity().onConnectivityChanged);
        },
      ),
    ),
  );
}

Future<void> _initializeFirebase() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (error, stackTrace) {
    debugPrint('Firebase initialization failed: $error');
    debugPrintStack(stackTrace: stackTrace);
    rethrow;
  }
}

class QuizArenaApp extends StatefulWidget {
  const QuizArenaApp({
    super.key,
    this.initializeFirebase = _initializeFirebase,
    this.createAuthViewModel = AuthViewModel.new,
  });

  final Future<void> Function() initializeFirebase;
  final AuthViewModel Function() createAuthViewModel;

  @override
  State<QuizArenaApp> createState() => _QuizArenaAppState();
}

class _QuizArenaAppState extends State<QuizArenaApp> {
  late Future<void> _initialization = _startInitialization();

  Future<void> _startInitialization() async {
    final initialization = Future<void>.sync(widget.initializeFirebase);
    final splashDuration = WidgetsBinding.instance.endOfFrame.then(
      (_) => Future<void>.delayed(const Duration(seconds: 2)),
    );
    await Future.wait([initialization, splashDuration]);
  }

  void _retryInitialization() {
    setState(() {
      _initialization = _startInitialization();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initialization,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _StartupApp(screen: const SplashScreen());
        }
        if (snapshot.hasError) {
          return _StartupApp(
            screen: FirebaseErrorScreen(onRetry: _retryInitialization),
          );
        }

        return ChangeNotifierProvider(
          create: (context) => widget.createAuthViewModel(),
          child: Builder(
            builder: (context) => ChangeNotifierProvider<ProfileProvider>.value(
              value: context.read<AuthViewModel>().profileProvider,
              child: _LocalPlayerRecording(
                child: _AppGate(onRetry: _retryInitialization),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Keeps the players table in the local database up to date with the
/// signed-in account: its nickname, its total points and whether it is a
/// guest. Tests may run without a PlayerStore, and then nothing is saved.
class _LocalPlayerRecording extends StatefulWidget {
  const _LocalPlayerRecording({required this.child});

  final Widget child;

  @override
  State<_LocalPlayerRecording> createState() => _LocalPlayerRecordingState();
}

class _LocalPlayerRecordingState extends State<_LocalPlayerRecording> {
  LocalPlayerRecorder? _recorder;

  @override
  void initState() {
    super.initState();
    PlayerStore? store = Provider.of<PlayerStore?>(context, listen: false);
    if (store == null) {
      return;
    }
    AuthViewModel auth = context.read<AuthViewModel>();
    ProfileProvider profile = context.read<ProfileProvider>();
    _recorder = LocalPlayerRecorder(
      store: store,
      changes: Listenable.merge([auth, profile]),
      currentPlayer: () {
        User? user = auth.currentUser;
        if (user == null) {
          return null;
        }
        return PlayerStore.playerFor(
          uid: user.uid,
          isGuest: user.isAnonymous,
          profile: profile.profile,
        );
      },
    )..start();
  }

  @override
  void dispose() {
    _recorder?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The theme mode the player chose. Tests and the startup screens may run
/// without a SettingsProvider, and then the app follows the system.
ThemeMode _themeModeOf(BuildContext context) {
  return Provider.of<SettingsProvider?>(context)?.themeMode ?? ThemeMode.system;
}

/// The app while Firebase starts, or after it failed to start. Nobody is
/// signed in yet, so it is a small app of its own; a new one replaces it
/// for each screen, so a retry always starts from a clean stack.
class _StartupApp extends StatelessWidget {
  const _StartupApp({required this.screen});

  final Widget screen;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      key: ValueKey(screen.runtimeType),
      title: 'Quiz Arena',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _themeModeOf(context),
      scrollBehavior: const SoftStretchScrollBehavior(),
      home: screen,
    );
  }
}

/// Which top-level screen the player is on.
enum _Gate { splash, error, login, completeProfile, home }

/// The one MaterialApp of the signed-in app. It chooses the screen from the
/// login state, so the theme, the navigator and the providers all live as
/// long as the app does.
class _AppGate extends StatefulWidget {
  const _AppGate({required this.onRetry});

  final VoidCallback onRetry;

  @override
  State<_AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<_AppGate> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  // Lets the navigator keep its state when the challenges provider is added
  // above it on login and removed again on logout.
  final GlobalKey _navigatorHostKey = GlobalKey();
  _Gate? _shown;

  _Gate _gateFor(AuthViewModel auth, ProfileProvider profile) {
    if (auth.isInitializing) {
      return _Gate.splash;
    }
    if (auth.hasSessionError) {
      return _Gate.error;
    }
    final user = auth.currentUser;
    if (user == null || auth.isRegistering) {
      return _Gate.login;
    }
    if (!user.isAnonymous &&
        !auth.isUpgradingGuest &&
        (profile.needsProfile || profile.profile?.isComplete != true)) {
      // Still loading the profile: show the splash, not the form.
      if (!profile.needsProfile && profile.errorMessage == null) {
        return _Gate.splash;
      }
      return _Gate.completeProfile;
    }
    return _Gate.home;
  }

  Widget _screenFor(_Gate gate, AuthViewModel auth) {
    switch (gate) {
      case _Gate.splash:
        return const SplashScreen();
      case _Gate.error:
        return FirebaseErrorScreen(onRetry: widget.onRetry);
      case _Gate.login:
        return const LoginScreen();
      case _Gate.completeProfile:
        return CompleteProfileScreen(key: ValueKey(auth.currentUser?.uid));
      case _Gate.home:
        return const HomeScreen();
    }
  }

  /// A screen that was pushed on top (profile, sign-up, a game) must not
  /// stay when the app switches to another top-level screen, for example
  /// after logout.
  void _showGate(_Gate gate) {
    if (_shown == gate) {
      return;
    }
    final bool changed = _shown != null;
    _shown = gate;
    if (changed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _navigatorKey.currentState?.popUntil((route) => route.isFirst);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthViewModel auth = context.watch<AuthViewModel>();
    final ProfileProvider profile = context.watch<ProfileProvider>();
    final _Gate gate = _gateFor(auth, profile);
    _showGate(gate);
    final String? uid = auth.currentUser?.uid;

    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Quiz Arena',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _themeModeOf(context),
      scrollBehavior: const SoftStretchScrollBehavior(),
      home: _screenFor(gate, auth),
      builder: (context, child) {
        final Widget navigator = KeyedSubtree(
          key: _navigatorHostKey,
          child: child ?? const SizedBox.shrink(),
        );
        if (gate != _Gate.home || uid == null) {
          return navigator;
        }
        return ChangeNotifierProvider(
          key: ValueKey(uid),
          create: (context) => ChallengesProvider(
            uid: uid,
            questionSource: context.read<QuestionSource>(),
            attemptStore: Provider.of<ChallengeAttemptStore?>(
              context,
              listen: false,
            ),
          ),
          child: navigator,
        );
      },
    );
  }
}
