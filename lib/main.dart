import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/challenges_provider.dart';
import 'providers/profile_provider.dart';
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
import 'services/pack_repository.dart';
import 'services/pack_sharing.dart';
import 'services/pending_score_store.dart';
import 'services/question_source.dart';
import 'services/score_sync.dart';
import 'services/solo_result_saver.dart';
import 'services/sound_service.dart';
import 'services/shared_pack_store.dart';
import 'services/trivia_api.dart';
import 'services/user_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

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

  PackRepository packRepository = PackRepository(
    () => localDatabase.database,
  );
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

  runApp(
    MultiProvider(
      providers: [
        Provider<PendingScoreStore>.value(value: pendingScores),
        Provider<ChallengeAttemptStore>.value(value: challengeAttempts),
        Provider<PackRepository>.value(value: packRepository),
        Provider<PackSharing>.value(value: packSharing),
        Provider<ScoreSync>.value(value: scoreSync),
        Provider<LocalDatabase>.value(value: localDatabase),
        Provider<SoundService>(
          create: (context) => AssetSoundService(),
          dispose: (context, sounds) => sounds.dispose(),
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
          return _buildApp(const SplashScreen());
        }
        if (snapshot.hasError) {
          return _buildApp(FirebaseErrorScreen(onRetry: _retryInitialization));
        }

        return ChangeNotifierProvider(
          create: (context) => widget.createAuthViewModel(),
          child: Builder(
            builder: (context) => ChangeNotifierProvider<ProfileProvider>.value(
              value: context.read<AuthViewModel>().profileProvider,
              child: Consumer2<AuthViewModel, ProfileProvider>(
                builder: (context, auth, profile, child) {
                  if (auth.isInitializing) {
                    return _buildApp(const SplashScreen());
                  }
                  if (auth.hasSessionError) {
                    return _buildApp(
                      FirebaseErrorScreen(onRetry: _retryInitialization),
                    );
                  }
                  final user = auth.currentUser;
                  if (user == null || auth.isRegistering) {
                    return _buildApp(const LoginScreen());
                  }
                  if (!user.isAnonymous &&
                      !auth.isUpgradingGuest &&
                      (profile.needsProfile ||
                          profile.profile?.isComplete != true)) {
                    if (!profile.needsProfile && profile.errorMessage == null) {
                      return _buildApp(const SplashScreen());
                    }
                    return _buildApp(
                      CompleteProfileScreen(key: ValueKey(user.uid)),
                    );
                  }
                  return ChangeNotifierProvider(
                    key: ValueKey(user.uid),
                    create: (context) => ChallengesProvider(
                      uid: user.uid,
                      questionSource: context.read<QuestionSource>(),
                      attemptStore: Provider.of<ChallengeAttemptStore?>(
                        context,
                        listen: false,
                      ),
                    ),
                    child: _buildApp(const HomeScreen()),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildApp(Widget screen) {
    return MaterialApp(
      key: ValueKey(screen.runtimeType),
      title: 'Quiz Arena',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
      ),
      home: screen,
    );
  }
}
