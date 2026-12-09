import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'screens/firebase_error_screen.dart';
import 'screens/user_account/login_screen.dart';
import 'screens/user_account/splash_screen.dart';
import 'services/database_key.dart';
import 'services/database_lifecycle.dart';
import 'services/local_database.dart';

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

  runApp(
    Provider<LocalDatabase>.value(
      value: localDatabase,
      child: const QuizArenaApp(),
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
  });

  final Future<void> Function() initializeFirebase;

  @override
  State<QuizArenaApp> createState() => _QuizArenaAppState();
}

class _QuizArenaAppState extends State<QuizArenaApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late Future<void> _initialization = _startInitialization();

  Future<void> _startInitialization() async {
    final initialization = Future<void>.sync(widget.initializeFirebase);
    final splashDuration = WidgetsBinding.instance.endOfFrame.then(
      (_) => Future<void>.delayed(const Duration(seconds: 2)),
    );
    await Future.wait([initialization, splashDuration]);
    if (!mounted) return;

    _navigatorKey.currentState!.pushReplacement<void, void>(
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  void _retryInitialization() {
    setState(() {
      _initialization = _startInitialization();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => AuthViewModel(),
      child: MaterialApp(
        navigatorKey: _navigatorKey,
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
        home: FutureBuilder<void>(
          future: _initialization,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const SplashScreen();
            }
            if (snapshot.hasError) {
              return FirebaseErrorScreen(onRetry: _retryInitialization);
            }
            return const SplashScreen();
          },
        ),
      ),
    );
  }
}
