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
- **The question source is chosen once, in `main.dart`:** `Provider<QuestionSource>.value(value: SampleQuestionSource())`. Every mode reads it with `context.read<QuestionSource>()` (or through its provider), so screens never create a source themselves.
- `SampleQuestionSource` returns 20 built-in questions and is only a placeholder. **Member 2:** add an `ApiQuestionSource` that implements `QuestionSource`, then change only that line in `main.dart`. **Member 4:** to add the offline fallback, wrap it in the same place, for example `CachedQuestionSource(inner: ApiQuestionSource(), cache: ...)`. Pass-and-play and friend challenges then use it automatically.

### Scoring
`lib/services/score_calculator.dart` is the one place where points are calculated:
- correct answer: **100** points
- speed bonus: up to **+50**, depending on how much time was left
- streak bonus: **+10** for each correct answer in a row after the first, up to **+50**
- wrong answer or time ran out: **0**

**Member 2** owns these rules and can change the numbers. Every mode that uses `ScoreCalculator` picks up the change automatically.

### Pass-and-play (Member 3, done)
- 2–4 players on one phone, each with a different name (max 15 characters).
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
  createdAt, completedAt

results/{challengeId}_{uid}
  uid, challengeId, mode: "challenge", opponentUid, opponentNickname,
  category, difficulty, points, correct, totalQuestions, timeMs, bestStreak,
  outcome: win | loss | tie | null, createdAt
```
Flow:
- The challenger finds a friend by nickname, picks the settings, and fetches the questions **once**. They are stored in the challenge, so both players answer the same questions.
- The challenger can play straight away. The friend has to accept first (or decline).
- Each player plays once with the normal 20 second timer and `ScoreCalculator`. Leaving during the game sends the score so far.
- The winner uses the same rule as pass-and-play.

**A challenge only counts once.** `ChallengeService.submitScore` does everything in one Firestore transaction:
1. If this player already has a score in the challenge, it does nothing. A retry or double-tap is safe.
2. It writes the player's score and `results/{challengeId}_{uid}`. The fixed id means a re-sync overwrites the same document instead of making a new one.
3. If the opponent has already played **and** `status != "completed"`, it sets `winnerUid`, sets `status = "completed"`, fills in both results' `outcome`, and adds each player's points to the leaderboards (`LeaderboardService.addPoints`), all in that same transaction.

**Member 2:** challenges get their questions from the shared `QuestionSource` in `main.dart`, so nothing to change for the source. `new_challenge_screen.dart` still has a fixed category list. Swap in the API categories there.
**Member 4:** if offline games are uploaded later, use the same idea: a fixed result id and a transaction that skips results that already exist.
**Member 5:** for "challenge received / finished" notifications, use `ChallengesProvider` (available on every screen after login). Its `challenges` list updates live, so react to new `pending` challenges or a `status` changing to `completed`.

### Leaderboards, match history & stats (Member 3)
Firestore layout:
```
users/{uid}.totalPoints                      // all-time leaderboard
leaderboards/{week}/entries/{uid}            // weekly leaderboard
  nickname, points
results/{gameId}_{uid}                       // one per game per player, used for history and stats
  uid, mode: "solo" | "challenge", category, difficulty, points, correct,
  totalQuestions, timeMs, bestStreak, outcome, createdAt
  (challenges also have challengeId, opponentUid, opponentNickname)
```
- **Points are only added in one place:** `LeaderboardService.addPoints(transaction, uid, nickname, points)`. It adds to `users/{uid}.totalPoints` and to this week's entry with `FieldValue.increment`. Always call it **inside the same transaction that saves the result**, so the leaderboard can't drift from the results and a result can't count twice.
- **Week key:** ISO week of the device date, for example `2026-W50` (`LeaderboardService.weekKey`). A new week has no entries, so the weekly board starts empty on its own.
- **Leaderboard screen:** All time and This week tabs, top 50, players with equal points share a rank, and your own rank is always shown at the top. Your rank is "how many players have more points than you + 1".
- **History & Stats screen:** reads all `results` where `uid` is you, newest first. Stats are worked out from that list: accuracy (correct ÷ questions), games played, challenge wins/losses/ties, best streak, points earned, and a per-category breakdown (`Mixed` when the category was "any").
- This query needs a composite index (`results`: `uid` ascending, `createdAt` descending). It is in `firestore.indexes.json`.
- **Pass-and-play is not saved** to history or the leaderboards, because we can't tell which player on the shared phone is the logged-in user.

**Member 2 (solo games):** when a solo game ends, save it like this. The points then appear on both leaderboards and in history:
```dart
ResultService results = ResultService();
String gameId = results.newGameId();
await results.saveSoloResult(
  gameId: gameId,
  uid: FirebaseAuth.instance.currentUser!.uid,
  category: category,
  difficulty: difficulty,
  points: player.score,
  correct: player.correctCount,
  totalQuestions: questions.length,
  timeMs: player.totalTimeMs,
  bestStreak: player.bestStreak,
);
```
Create the `gameId` **once per game**. `saveSoloResult` uses the fixed id `{gameId}_{uid}` and does nothing if that result already exists, so calling it again (retry, double-tap) never adds points twice.

**Member 4 (offline games):** store the `gameId` with the offline game and upload it later through `saveSoloResult` with that same id. Re-uploading the same game is then safe.

### Home screen
`lib/screens/home_screen.dart` is a placeholder with Pass & Play, Friend Challenges, Leaderboards and History & Stats buttons. **Member 5** can redesign it. Just keep buttons that open `PassAndPlaySetupScreen`, `ChallengesScreen`, `LeaderboardScreen` and `HistoryScreen`.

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

