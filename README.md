# QUIZ ARENA 🎮

### Trivia Challenge Game

QUIZ ARENA is a mobile quiz game built using Flutter. Players can answer questions, earn points, play with friends, and compete to get the highest scores.

## Features

The app will include:

- **Login & Sign Up** – Create an account or log in.
- **Solo Mode** – Play quizzes on your own.
- **Multiplayer Mode** – Play with friends on the same phone.
- **Friend Challenges** – Challenge friends to beat your score.
- **Leaderboards** – See the highest scores and player rankings.
- **Custom Quizzes** – Create and share your own questions.
- **Offline Mode** – Play saved questions without internet.
- **Voice Features** – Listen to questions and answer using your voice.
- **Notifications** – Get reminders and challenge updates.
- **Light & Dark Mode** – Choose your preferred app theme.

## Technologies Used

- **Flutter & Dart** – Build the mobile app.
- **Firebase Authentication** – Manage user accounts.
- **Cloud Firestore** – Store online data.
- **SQLite** – Save data on the phone.
- **Dio** – Connect to the quiz API.
- **Open Trivia Database API** – Get quiz questions.
- **Provider** – Manage app data and updates.

## Team Decisions

Please follow these so our parts fit together. If you need to change one, tell the team and update this section.

### State management
We use **Provider** (`ChangeNotifier` + `ChangeNotifierProvider`), not Bloc. Put state classes in `lib/providers/`.
- **Screens never call services directly.** A screen calls a provider, and the provider calls the services. For example `ChallengesScreen → ChallengesProvider → ChallengeService`. Data classes a screen needs go in `lib/models/`.
- **Game logic, including the question timer, lives in the provider**, not in widgets. `PassAndPlayGame` and `ChallengeGame` each own a `QuestionTimer` (`lib/services/question_timer.dart`) and keep `secondsLeft`, `answered` and `selectedAnswer`. `QuestionView` is a `StatelessWidget` that only shows those values and calls `chooseAnswer`. State in a provider survives layout rebuilds such as rotation.
- **App-wide providers are created in `main.dart`:** `LocalDatabase`, `QuestionSource` and `AuthViewModel` for everyone, and `ChallengesProvider` once a user is logged in (it is removed on logout). Screen-only providers (`PassAndPlayGame`, `ChallengeGame`, `LeaderboardProvider`, `HistoryProvider`) are created when their screen opens.

### Folder structure
```
lib/
  main.dart                 app entry point and themes
  models/                   plain data classes (Question, Player, ...)
  providers/                ChangeNotifier state classes
  services/                 APIs, databases, scoring, other logic without UI
  screens/                  one file per screen
    <feature>/              screens and widgets for one feature
```

### Questions (shared by all game modes)
- `lib/models/question.dart` is the shared `Question` model. Its fields match the Open Trivia DB response: `text`, `category`, `difficulty`, `correctAnswer`, `incorrectAnswers`. The answer buttons are shuffled once when a question is created.
- `lib/services/question_source.dart` is the shared interface: `getQuestions(amount, category, difficulty)`. Any place that gets questions (the API with Dio, the offline SQLite cache, custom packs) should implement it. Game modes then work with all of them.
- **The question source is chosen once, in `main.dart`:** `Provider<QuestionSource>.value(value: CachedQuestionSource(inner: apiQuestionSource, cache: QuestionCache(...)))`. The Open Trivia API (`ApiQuestionSource`, Member 2) is wrapped by the offline cache (`CachedQuestionSource`, Member 4), so solo, pass-and-play and friend challenges all play saved questions when there is no internet. Every mode reads it with `context.read<QuestionSource>()` (or through its provider), so screens never create a source themselves.
- `SampleQuestionSource` (20 built-in questions) was the placeholder before the API existed. The app no longer uses it.

### Scoring
`lib/services/score_calculator.dart` is the one place where points are calculated:
- correct answer: **100** points
- speed bonus: up to **+50**, depending on how much time was left
- streak bonus: **+10** for each correct answer in a row after the first, up to **+50**
- wrong answer or time ran out: **0**

**Member 2** owns these rules and can change the numbers. Every mode that uses `ScoreCalculator` picks up the change automatically.

### Pass-and-play (Member 3, done)
- 2–4 players on one phone, each with a different name (max 15 characters).
- The setup screen has a category (from the API, via the shared `CategoryField` widget), a difficulty and 5–50 questions (`validateQuestionCount`).
- The question screen shows the player's score and puts the answers in a 2×2 grid in landscape or on screens 600px and wider (same rule as the solo screen).
- Everyone gets the same questions in the same order, with 20 seconds per question. Each player plays their whole turn, then passes the phone.
- After an answer, a player only sees whether they were right. The correct answers appear on the results screen at the end, so earlier players can't tell later ones.
- The highest score wins. If scores are equal, the lower total answer time wins. If both are equal, it's a tie.
- **Pass-and-play scores do NOT count on the leaderboards**, because we can't check who played on a shared phone.
- The ranking rule lives in `ScoreCalculator.compareResults`, so every mode decides winners the same way.

### Firebase
- Packages: `firebase_core`, `cloud_firestore`, `firebase_auth`. `main.dart` calls `Firebase.initializeApp()` and shows an error screen with a retry button if it fails.
- Security rules are in `firestore.rules` and indexes in `firestore.indexes.json`, both at the project root. After changing either one, publish it: paste the rules into the Firebase console (Firestore → Rules → Publish), or run `firebase deploy --only firestore` with the Firebase CLI. Editing the file alone does nothing.

### Users
- The logged-in user comes from `FirebaseAuth.instance.currentUser`.
- Sign-up creates a document `users/{uid}` (`UserService.createUser`, called from `AuthViewModel.register`) with:
  - `nickname`: the name shown to others (unique)
  - `nicknameLower`: the same nickname in lowercase, used to find friends without caring about upper/lower case
  - `totalPoints`: a number that starts at `0` (all-time leaderboard total)
  - `createdAt`
- Nicknames are unique ignoring upper/lower case. Sign-up also writes `nicknames/{nicknameLower}` with `{uid}`, and the rules only let that document be created once. Sign-up checks it first and shows "This nickname is already taken."
- Nicknames are 3–15 characters, using only letters, numbers and `_`, because they are used as a document id.
- Accounts made before this change have no `users` document. Delete them in the Firebase console (Authentication → Users) and sign up again.
- `lib/services/user_service.dart` reads these fields. If you rename them, update that file too.

### Friend challenges (Member 3)
Firestore layout:
```
challenges/{challengeId}
  fromUid, fromNickname, toUid, toNickname
  players: [fromUid, toUid]                 // used to list "my challenges"
  status: pending | accepted | completed | declined
  category, difficulty                       // null means "any"
  questions: [ {text, category, difficulty, correctAnswer, incorrectAnswers} ]
  scores: { <uid>: { points, correct, timeMs, submittedAt } }
  winnerUid                                   // null when completed means a tie
  startedBy: [uid]                            // players who pressed Start
  createdAt, completedAt

results/{challengeId}_{uid}
  uid, challengeId, mode: "challenge", opponentUid, opponentNickname,
  category, difficulty, points, correct, totalQuestions, timeMs, bestStreak,
  outcome: win | loss | tie | declined | null, createdAt
```
Flow:
- The challenger finds a friend by nickname, picks the settings (5–50 questions), and fetches the questions **once**. They are stored in the challenge, so both players answer the same questions.
- The challenger can play straight away. The friend has to accept first (or decline). If the friend declines after the challenger played, the challenger's result gets `outcome: "declined"`.
- Each player plays once with the normal 20 second timer and `ScoreCalculator`. Leaving during the game sends the score so far.
- The winner uses the same rule as pass-and-play (`Challenge.pickWinner`).
- The challenge list has a Sent / Received filter. Guests see a "create an account" message instead, because friends find each other by nickname.

**Only the first attempt counts, even offline:**
- Pressing Start saves the attempt in SQLite right away (`ChallengeAttemptStore`, using the `matches`, `match_answers` and `pending_scores` tables with mode `"challenge"`) and updates it after every answer. It also adds the player to `startedBy`.
- If the upload fails (no internet), the game ends on a "saved, will be sent later" screen. `ChallengesProvider` uploads saved attempts when the connection comes back (`connectivity_plus`), and also when the challenge screens open.
- A challenge with a saved attempt, or with the player in `startedBy`, can't be played again. If someone started on another phone and never finished, they get a "Send 0 points" button so the challenge can still end.
- `PendingScoreStore.pending()` only returns solo rows, so Member 4's `ScoreSync` never uploads challenge attempts as solo games.

**A challenge only counts once.** `ChallengeService.submitScore` does everything in one Firestore transaction:
1. If this player already has a score in the challenge, it does nothing. A retry or double-tap is safe.
2. It writes the player's score and `results/{challengeId}_{uid}`. The fixed id means a re-sync overwrites the same document instead of making a new one.
3. If the opponent has already played **and** `status != "completed"`, it sets `winnerUid`, sets `status = "completed"`, fills in both results' `outcome`, and adds each player's points to the leaderboards (`LeaderboardService.addPoints`), all in that same transaction.

**Security rules for challenges:** a challenge can only be created as `pending` by its sender, to someone else, with 1–50 questions. An update may only change `status`, `scores`, `winnerUid`, `completedAt` and `startedBy`; a player can only write their own score and their own `startedBy` entry; only the invited player can accept or decline.

**Member 5:** for "challenge received / finished" notifications, use `ChallengesProvider` (available on every screen after login). Its `challenges` list updates live, so react to new `pending` challenges or a `status` changing to `completed`.

### Leaderboards, match history & stats (Member 3)
Firestore layout:
```
users/{uid}.totalPoints                      // all-time leaderboard
leaderboards/{week}/entries/{uid}            // weekly leaderboard: best single game
  nickname, points
results/{gameId}_{uid}                       // one per game per player, used for history and stats
  uid, mode: "solo" | "challenge", category, difficulty, points, correct,
  totalQuestions, timeMs, bestStreak, outcome, createdAt
  (challenges also have challengeId, opponentUid, opponentNickname)
```
- **Points are only added in one place:** `LeaderboardService.addPoints`. It adds every game to `users/{uid}.totalPoints` (all time), and keeps **each player's best single game of the week** in the weekly entry (the spec's "keeping each player's best weekly score"). Always call it **inside the same transaction that saves the result**, so the leaderboard can't drift from the results and a result can't count twice. Because a Firestore transaction must read before it writes, call `readWeeklyBest` first, then `addPoints(..., weeklyBest: ...)`.
- **Week key:** ISO week, for example `2026-W50` (`LeaderboardService.weekKey`). A solo score uploaded later counts for the week it was **played** (`SoloGameSummary.playedAt`). A new week has no entries, so the weekly board starts empty on its own.
- **Leaderboard screen:** All time and This week tabs, top 50, players with equal points share a rank (`Leaderboard.sharedRanks`), and your own rank is always shown at the top. Your rank is "how many players have more points than you + 1". Guests can look but aren't ranked.
- **History & Stats screen:** reads all `results` where `uid` is you, newest first, plus games saved on the phone that aren't uploaded yet (`LocalMatchHistory`, shown with an upload icon). Without internet it shows every game stored on the phone under an "offline" banner. Stats are worked out from that list: accuracy (correct ÷ questions), games played, challenge wins/losses/ties, best streak, points earned, and a per-category breakdown (`Mixed` when the category was "any").
- **Accuracy charts** (`fl_chart`): a correct/wrong donut, accuracy in the last 10 games, and one bar per category.
- This query needs a composite index (`results`: `uid` ascending, `createdAt` descending). It is in `firestore.indexes.json`.
- **Pass-and-play is not saved** to history or the leaderboards, because we can't tell which player on the shared phone is the logged-in user.

**Solo games** are saved through `ResultService.saveSoloResult` (called by `FirestoreSoloResultSaver`). It uses the fixed id `{gameId}_{uid}` and does nothing if that result already exists, so a retry or an offline re-upload never adds points twice.

### Theme colours in Member 3 screens
Member 3 screens take every colour from `Theme.of(context).colorScheme` and every text style from the `TextTheme`: a correct answer uses `primaryContainer`, a wrong one `errorContainer`, trophies and first place use `tertiary`/`tertiaryContainer`. **Member 5:** changing the theme in `main.dart` changes these screens too.

### Testing (Member 3)
Classes take their dependencies in the constructor so tests can pass fakes: `ChallengeService({db, leaderboard})`, `LeaderboardService({db})`, `ResultService({db, leaderboard})`, `ChallengesProvider(challengeService:, userService:, attemptStore:, connectivityChanges:)`, `HistoryProvider(uid, service:, local:)`, `LeaderboardProvider(uid, service:)`. `Challenge.fromMap` and `GameResult.fromMap` build models without Firestore. Pure logic to unit-test: `Challenge.pickWinner` / `outcomeFor` / `canPlay`, `LeaderboardService.isNewWeeklyBest` / `weekKey`, `Leaderboard.sharedRanks`, `PlayerStats`, `HistoryProvider.merge`.

The Member 3 tests (unit, repository, view-model, widget and integration) are listed with their IDs in `test/MEMBER3_TEST_CASES.md`, ready to copy into the project document. They need no internet or Firebase project:
- **Dev packages:** `fake_cloud_firestore` (Firestore with transactions, used by the service tests and the friend challenge integration test) and `fake_async` (controls the question timer in view-model tests).
- **Shared fakes:** `test/helpers/member3_fakes.dart` has a fake `QuestionSource`, `ChallengeService`, `UserService`, an in-memory `ChallengeAttemptStore` and sample questions whose right answer is always `right <n>`. Other members can reuse them.
- `HistoryScreen` and `LeaderboardScreen` take an optional `service:` so widget tests can pass a fake. The app doesn't pass one, so they use Firestore as before.
- Integration tests: `integration_test/pass_and_play_test.dart` and `integration_test/friend_challenge_test.dart` (run with `-d <emulator id>`). **Whoever builds the adb auto-test script:** include these two files.

### App design, Home, voice and notifications (Member 5)

**Theme and settings**
- `lib/theme/app_theme.dart` builds the light and dark themes (Material 3, one seed colour). `lib/theme/app_spacing.dart` holds the gaps, widths and corner radius as a theme extension, so a screen writes `context.spacing.lg`, never `16`. `lib/theme/breakpoints.dart` decides when a screen counts as wide (600 px, the same rule as the answer grid).
- **Screens take colours from `Theme.of(context).colorScheme`, text from `Theme.of(context).textTheme` and gaps from `context.spacing`.** `test/theme/no_hard_coded_style_test.dart` fails, with the file and line, when a screen or provider writes a colour, a `TextStyle`, a fixed gap, a fixed width or a radius by hand. Add a step to `AppSpacing` instead of a number.
- There is one `MaterialApp`, in `main.dart`. The theme mode (System / Light / Dark) is in `SettingsProvider` and saved with `SharedPreferencesAsync` (`SettingsStore`), so it is still there after a restart. The Settings screen (gear icon on Home) also has sound effects, notifications and voice.

**Home screen and daily challenge**
- `lib/screens/home_screen.dart` is the shell with four tabs: Home, Leaderboards, History and Profile. A phone gets a bottom `NavigationBar`, a tablet or a phone on its side gets a `NavigationRail`.
- The Home tab (`lib/screens/home/`) shows the streak, the daily challenge and four game modes: Solo, Pass & Play, Challenge a friend and Custom packs.
- **Streak:** `StreakCalculator` counts days in a row with a game, from the play history (`PlayHistorySource`: solo games and friend challenge attempts). A streak is still alive today if the last game was yesterday.
- **Daily challenge:** the same category for every player on a given day (`DailyChallenge.forDay`), 10 questions, any difficulty. "Done today" is kept per player on the phone (`DailyChallengeStore`). It uses `GameSetupScreen(daily:)`, so it is a normal solo game and counts like one.

**Voice** (`flutter_tts`, `speech_to_text`)
- **Read aloud:** `VoiceProvider` reads the question and then every answer with its letter (A to D). It is off until the player turns on "Read questions aloud" in Settings. The 20 second timer keeps running while it reads. The speaker button on the question reads it on demand.
- **Answer by voice:** the microphone button listens once. `VoiceAnswerParser` accepts "option B" (not the letter alone), a position ("the third one") or the answer itself, and does **not** guess when two answers are close or the answer is hidden by 50/50. The answer goes through the normal `chooseAnswer`, so scoring is unchanged.
- **Voice commands:** the microphone in the Home top bar understands "solo", "pass and play", "daily challenge", "challenges", "packs", "leaderboard", "history", "profile", "settings", "home", "dark mode", "light mode" and "back" (`VoiceCommandParser`).
- The shared `QuestionView` / `SoloQuestionView` / challenge screen show a `VoiceBar`. Without a `VoiceProvider` they look and work as before.
- Android needs the `RECORD_AUDIO` permission and `<queries>` entries, already in the manifest.

**Notifications** (`flutter_local_notifications`, the one package that is not from the lectures)
- Four kinds: a friend sends a challenge, a challenge result is ready, a daily challenge reminder, and "your streak is about to end" (20:00 if you have a streak and have not played today). Each can be turned off in Settings, and the reminder time can be changed.
- `NotificationPlanner` decides what to show (pure functions, easy to test). `NotificationCoordinator` runs it: it watches `ChallengesProvider` and `HomeProvider`, remembers which challenges were already announced (per player, so a new phone does not announce old ones), and plans the reminders again when the numbers or the settings change. `HomeScreen` starts it and routes taps.
- **Tapping a notification** opens the related screen: a challenge opens `ChallengeDetailsScreen`, the daily reminder opens the daily challenge (not if it is already done), the streak reminder opens Home. A tap that started the app waits until Home is up.
- **Limit (no server):** challenge and result notifications only appear while the app process is alive (open or in the background). The two reminders are alarms scheduled on the phone, so they appear even if the app is closed. They can be a few minutes late (inexact alarms, so no exact-alarm permission). Each reminder is planned for its next time; opening the app plans the next one.
- The Android build needs `compileSdk = 37` and core library desugaring (both set in `android/app/build.gradle.kts`), and the `POST_NOTIFICATIONS` permission with two receivers (in the manifest). Install Android SDK platform 37 if the build asks for it.

**Tests and plan:** the Member 5 tests are listed with IDs in `test/MEMBER5_TEST_CASES.md`, including the manual checks to do on a phone. They use fakes (`test/helpers/home_fakes.dart`, `voice_fakes.dart`, `notification_fakes.dart`, `memory_settings_store.dart`) and need no internet, Firebase or permissions. Integration test: `integration_test/daily_voice_notification_test.dart` (**auto-test script:** include it).

### Offline mode, sync and question packs (Member 4)

**Local database** (`sqflite_sqlcipher`)
- `LocalDatabase` (`lib/services/local_database.dart`) opens one SQLite file with these tables: `players`, `categories`, `cached_questions`, `question_packs`, `pack_questions`, `matches`, `match_answers`, `pending_scores`. Foreign keys are on (`PRAGMA foreign_keys`), so deleting a pack deletes its questions and deleting a match deletes its answers. Indexes match the main queries: offline questions by `(category, used)`, packs by `updated_at`, history by `(player_uid, played_at)`, the upload queue by `created_at`.
- It is created once in `main.dart` and shared with Provider. **Don't open a second database:** use `context.read<LocalDatabase>()` or one of the stores below. A new table or column needs a new `LocalDatabase.version` and a step in `upgradeTables`.

**Encryption when the app is inactive**
- The whole file is encrypted with SQLCipher. The password is 32 random bytes made on the first launch (`DatabaseKey`) and kept in `flutter_secure_storage` (Android Keystore). It is never in the code or on GitHub.
- `DatabaseLifecycle` closes the database when the app is hidden, paused or closed, so nothing stays unlocked in memory. It reopens by itself the next time it is needed. It does **not** close on "inactive" (notification shade, a dialog), so a save in progress is not cut off.

**Offline questions**
- `CachedQuestionSource` wraps any `QuestionSource` (the Decorator pattern). Online, it returns the API questions and saves a copy in `cached_questions` (`QuestionCache`). When the API fails with **no internet, a timeout or a server error**, it plays saved questions instead.
- Other API errors (not enough questions, invalid settings, expired token, too many requests) are shown to the player, not hidden by the cache: the player is online, so saved questions would be the wrong answer to those problems. Rate limits are already spaced out by the retry interceptor.
- With nothing saved, "no internet" shows "No saved questions for offline play"; a timeout or server error shows its own message.
- **No repeats:** offline play takes questions with `used = 0`, marks them `used = 1`, and only starts a category and difficulty again when all its questions were used. Online games save questions as unused, so they don't use up the offline set.
- Categories are saved too (`CategoryCache`, Member 2), so the setup screens work offline.

**Offline scores and upload**
- `OfflineFirstSoloResultSaver` wraps `FirestoreSoloResultSaver` (`game_setup_screen.dart`). It saves the game in `matches` and `match_answers` and queues it in `pending_scores` **first**, then tries to upload with a 10 second timeout. Offline, the game is still shown as saved.
- `ScoreSync` uploads the queue when Firebase starts and whenever the connection comes back (`connectivity_plus`), and after any successful upload. One sync runs at a time. A score is removed from the queue only after Firestore confirms it. Guest games stay on the phone and are uploaded once the same account is upgraded (`canUpload`).
- Friend challenge attempts use the same tables (`ChallengeAttemptStore`, Member 3).

**Local players table**
- `PlayerStore` keeps the signed-in player in `players`: nickname, total points and whether it is a guest. `main.dart` updates it whenever the login or the profile changes. Games saved before the profile loads first write the placeholder nickname "Player", which is replaced as soon as the profile is known.

**Conflict strategy (Requirement #3)**

| Conflict | What happens | Why |
|---|---|---|
| A score upload is retried after a lost connection or a lost reply | The game id is made once and used for both the local row and `results/{gameId}_{uid}`. `ResultService` saves the result and the points in one transaction that does nothing if the result exists. The local queue entry is removed only after the upload is confirmed | The app may send a score more than once, but the server counts it once. Retrying is always safe, so the queue never needs to know whether a lost upload actually arrived |
| The same game is queued twice, or two syncs run together | `pending_scores.match_id` is the primary key (`INSERT OR IGNORE`); `ScoreSync` runs one sync at a time and runs again if asked during a sync | No duplicate work even before the server check |
| A queued score belongs to a guest or another account on the phone | It is uploaded only when that same account is signed in (Firestore rules also require it) | Points always go to the player who earned them |
| Online and offline question sets | `cached_questions.text` is unique; saving again never resets `used` | The offline set grows without duplicates and keeps its no-repeat order |
| A shared pack is edited | Only the author can write `packs/{id}` (app check and Firestore rules). The author's phone is the source of truth: "Update shared copy" replaces the online copy | One writer per pack, so there is nothing to merge |
| A shared pack is downloaded again | The downloaded copy is replaced by the online one. A download never replaces your own pack | The author's version wins for copies; your own work is never overwritten |
| A shared pack is deleted | The online copy is removed first; if that fails (offline), the pack is kept and the player is told | No online copy is left that nobody can remove |
| The database key no longer matches the file (reinstall with backup) | The database is created again | Saved questions download again. Unsent scores are lost, which is rare and better than an app that can't open its database |

We chose "offline first, then upload with idempotent writes" because the free Spark plan has no Cloud Functions: the app itself must make retries safe, and a fixed id plus a transaction gives the same result as sending each score exactly once.

**Question packs**
- Screens: `PackListScreen`, `PackEditorScreen`, `PackQuestionScreen`, `SharedPacksScreen` (`lib/screens/packs/`), with `PackListProvider`, `PackEditorProvider` and `SharedPacksProvider`. Storage: `PackRepository` (SQLite), sharing: `PackSharing` and `FirestoreSharedPackStore` (`packs/{packId}`).
- Validation (`PackValidator`): every question has text and four different, non-empty options with exactly one right answer; a pack has a title and 1 to 50 questions, with no question twice. The same rules run in the forms and again before saving.
- Packs work fully offline. Each account on the phone only sees its own packs. Downloaded packs can be played and deleted, not edited or shared again.
- Playing a pack uses the normal solo game through `PackQuestionSource`. **Pack games don't count on the leaderboards**, because the players write their own questions.
- The `packs` rule in `firestore.rules`: any signed-in player can read, only the author can create, update or delete.

**Tests:** listed with IDs in `test/MEMBER4_TEST_CASES.md`, with the manual checks for the emulator. Integration test: `integration_test/offline_score_sync_test.dart` (**auto-test script:** include it; it needs a device because it uses the real encrypted database).

### Tests
The template counter test was removed because it tested the old demo app.

## How to Run the Project

1. Download or clone the repository.
2. Open the project in Android Studio.
3. Run `flutter pub get` to install the required packages.
4. Start an Android emulator.
5. Run `flutter run` to launch the app.

*Note: the Firebase config files (`google-services.json` and `lib/firebase_options.dart`) are already in the repo, so the app connects to the team's Firebase project. You need to log in or sign up before reaching the home screen.*

## Project Status

 **In Development**

