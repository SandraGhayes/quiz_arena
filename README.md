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
- `SampleQuestionSource` returns 20 built-in questions and is only a placeholder. **Member 2:** add an `ApiQuestionSource` that implements `QuestionSource`, then swap it in inside `pass_and_play_setup_screen.dart`. **Member 4:** the offline cache can implement the same interface.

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
- Packages: `firebase_core`, `cloud_firestore`, `firebase_auth`. `main.dart` calls `Firebase.initializeApp()` and keeps going if Firebase isn't configured, so offline modes still work.
- Security rules are in `firestore.rules` at the project root. Paste them into the Firebase console (Firestore → Rules) after changing them.

### Users (needed from Member 1's login)
Friend challenges expect this, so please keep it when building auth:
- The logged-in user comes from `FirebaseAuth.instance.currentUser`.
- Every user has a document `users/{uid}` with:
  - `nickname`: the name shown to others (unique)
  - `nicknameLower`: the same nickname in lowercase, used to find friends without caring about upper/lower case
  - `totalPoints`: a number that starts at `0` (leaderboard total)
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
3. If the opponent has already played **and** `status != "completed"`, it sets `winnerUid`, sets `status = "completed"`, fills in both results' `outcome`, and adds each player's points to `users/{uid}.totalPoints`, all in that same transaction.

**Member 2:** `new_challenge_screen.dart` uses `SampleQuestionSource` and a fixed category list. Swap in `ApiQuestionSource` and the API categories there.
**Member 4:** if offline games are uploaded later, use the same idea: a fixed result id and a transaction that skips results that already exist.
**Member 5:** for "challenge received / finished" notifications, listen to `challenges` where `players` contains the user and react to new `pending` documents or `status` changing to `completed`.

### Home screen
`lib/screens/home_screen.dart` is a placeholder with Pass & Play and Friend Challenges buttons. **Member 5** can redesign it. Just keep buttons that open `PassAndPlaySetupScreen` and `ChallengesScreen`.

### Tests
The template counter test was removed because it tested the old demo app.

## How to Run the Project

1. Download or clone the repository.
2. Open the project in Android Studio.
3. Run `flutter pub get` to install the required packages.
4. Start an Android emulator.
5. Run `flutter run` to launch the app.

*Note: online features need the Firebase config files (`google-services.json` for Android, made with `flutterfire configure`). Without them the app still runs, but friend challenges show a "Firebase is not set up" message.*

## Project Status

 **In Development**

