# Member 3 tests: Multiplayer & Leaderboards

Test cases for pass-and-play, friend challenges, leaderboards, match history and stats.
None of them need internet or a Firebase project: Firestore is replaced by
`fake_cloud_firestore`, SQLite runs in memory with `sqflite_common_ffi`, and the
questions come from a fake `QuestionSource`.

## How to run

```
flutter test                                              # every unit and widget test
flutter test test/models test/services test/providers     # unit tests only
flutter test integration_test/pass_and_play_test.dart -d <device>
flutter test integration_test/friend_challenge_test.dart -d <device>
```

`<device>` is the emulator id from `flutter devices` (for example `emulator-5554`).

Shared fakes are in `test/helpers/member3_fakes.dart`.

## Unit tests: models

| ID | File | Test case | Expected result |
|---|---|---|---|
| M3-U01 | `test/models/challenge_test.dart` | Challenge result comparison (`pickWinner`) | More points wins; with equal points the faster total time wins; equal points and time is a tie |
| M3-U02 | same | `outcomeFor` | win / loss / tie for each player |
| M3-U03 | same | Who can play | The sender plays right away, the friend only after accepting; nobody plays twice; Start pressed on another phone blocks a second try; declined/completed can't be played |
| M3-U04 | same | `statusText` for every state | "New challenge from…", "Your turn to play", "Waiting for … to accept/play", "You left this challenge without finishing", won/lost/tie, declined |
| M3-U05 | same | `Challenge.fromMap` (Firestore parsing) | Reads players, status, the stored questions, scores, date and `startedBy`; missing fields get safe defaults |
| M3-U06 | same | `ChallengeAttempt.matchId` | Same id as the Firestore result (`{challengeId}_{uid}`) |
| M3-U07 | `test/models/game_result_test.dart` | `GameResult.fromMap` and `resultText` | Every field parsed; Won / Lost / Tie / Declined by opponent / Waiting for opponent / waiting to upload |
| M3-U08 | `test/models/player_stats_test.dart` | Accuracy statistics | Accuracy, games, wins/losses/ties, best streak, points, per-category accuracy, last-10-games chart data, no division by zero |
| M3-U09 | same | `Leaderboard.sharedRanks` | 100, 90, 90, 80 → 1, 2, 2, 4 |

## Unit tests: core logic and services

| ID | File | Test case | Expected result |
|---|---|---|---|
| M3-U10 | `test/services/compare_results_test.dart` | `ScoreCalculator.compareResults` | Points first, then the faster time; 0 only for a real tie |
| M3-U11 | `test/services/question_timer_test.dart` | Question countdown | Ticks every second, time-up once at 0, stop/restart work |
| M3-U12 | `test/services/leaderboard_service_test.dart` | ISO week keys | Correct weeks, including 1 Jan 2026, 31 Dec 2026 (W53), 1 Jan 2027 (still 2026-W53) |
| M3-U13 | same | Best weekly score | Only a higher score replaces the weekly entry; the all-time total is the sum |
| M3-U14 | same | Global and weekly boards (fake Firestore) | Sorted top 50, my rank, no rank without a profile or a game this week |
| M3-U15 | `test/services/challenge_service_test.dart` | Sending a challenge | The exact question set is stored once; both players see it |
| M3-U16 | same | Accept / decline | Only the friend can respond; declining after the sender played marks their game "declined" |
| M3-U17 | same | Only the first attempt counts | A second score from the same player is ignored |
| M3-U18 | same | Finishing a challenge | Winner picked, both results get an outcome, points go on both leaderboards in the same transaction |
| M3-U19 | same | Retried upload after a lost connection | No extra points after the challenge is completed |
| M3-U20 | same | Declined or deleted challenge | The score is refused with a clear message |
| M3-U21 | `test/services/result_service_test.dart` | Solo result uploaded twice | Counts once (fixed result id + transaction) |
| M3-U22 | same | Late upload | Counts for the week the game was played |

## Unit tests: repositories (SQLite)

| ID | File | Test case | Expected result |
|---|---|---|---|
| M3-R01 | `test/services/challenge_attempt_store_test.dart` | Save an attempt | One `matches` row (mode `challenge`), its `match_answers`, and a `pending_scores` row |
| M3-R02 | same | Save again after each answer | Updates the same match, no duplicates, answers replaced |
| M3-R03 | same | `pending(uid)` | Only that player's attempts that have not been uploaded |
| M3-R04 | same | `remove` | Leaves the upload queue but keeps the game for history |
| M3-R05 | same | Solo and challenge queues | Each queue ignores the other's rows |
| M3-R06 | `test/services/local_match_history_test.dart` | Games stored on the phone | Newest first, Firestore ids, "waiting to upload" flag |

## Unit tests: view-models

| ID | File | Test case | Expected result |
|---|---|---|---|
| M3-V01 | `test/providers/pass_and_play_game_test.dart` | Game states | loading → handoff → playing → handoff (next player) → finished; error when loading fails |
| M3-V02 | same | Scoring in pass-and-play | Streaks, timeout = wrong + full time, double tap ignored |
| M3-V03 | same | Winner and ties | Ranked by points then time; equal → tie with two winners |
| M3-V04 | same | Play again | Every score reset, new questions loaded |
| M3-V05 | `test/providers/challenge_game_test.dart` | Start saves on the phone | Attempt saved and marked started before the first answer |
| M3-V06 | same | Finish and upload | Score sent once, local copy removed |
| M3-V07 | same | Offline | Ends in "saved offline", the score is kept, "Try again now" uploads it |
| M3-V08 | same | Upload hangs | Times out after 10 s and is kept on the phone |
| M3-V09 | same | Quit in the middle | The rest counts as wrong with full time, the score so far is sent |
| M3-V10 | `test/providers/challenges_provider_test.dart` | Lists | Your turn / waiting / finished, Sent / Received filter |
| M3-V11 | same | One try per challenge | A saved score blocks playing again; a game started elsewhere must send 0 points |
| M3-V12 | same | Offline queue | Uploads at start-up and when the connection returns, skips the game being played, drops declined challenges |
| M3-V13 | same | Sending a challenge | Friend found by nickname (any case); unknown nickname, yourself, no questions, missing profile → clear errors |
| M3-V14 | `test/providers/history_and_leaderboard_provider_test.dart` | History | Firestore + not-uploaded games merged with no duplicates; offline fallback; error + retry |
| M3-V15 | same | Leaderboards | Loads both boards; error + retry |

## Widget tests

| ID | File | Test case | Expected result |
|---|---|---|---|
| M3-W01 | `test/screens/pass_and_play/pass_and_play_screens_test.dart` | Setup validation | Names required and unique (ignoring case), max 15 characters, 2–4 players, 5–50 questions |
| M3-W02 | same | Answer layout | One column on a phone, 2×2 grid in landscape and on tablets |
| M3-W03 | same | Rotation | Question, answers and the timer stay the same after rotating |
| M3-W04 | same | Question view | Score, timer (red in the last 5 s), right/wrong/time's-up feedback, the correct answer stays hidden |
| M3-W05 | same | Results | Winner or "It's a tie!", standings, answer review; back asks "Quit match?" |
| M3-W06 | `test/screens/challenges/challenge_screens_test.dart` | Challenges list | Guest notice, tabs, Sent/Received filter, error |
| M3-W07 | same | Playing a challenge | One-try rule, score + answer review, saved-offline screen, error screen, back = forfeit |
| M3-W08 | `test/screens/history/history_and_leaderboard_screens_test.dart` | Accuracy charts | Donut, line chart (needs 2 games), category bars best first |
| M3-W09 | same | History screen | Guest notice, match list, stats tab, empty, offline + Try again |
| M3-W10 | same | Leaderboard screen | My rank, shared ranks, "(you)", empty week, guests not ranked |

## Integration tests (run on the emulator)

| ID | File | Test case | Expected result |
|---|---|---|---|
| M3-I01 | `integration_test/pass_and_play_test.dart` | Full pass-and-play match with 3 players, rotating in the middle of a turn | Every player plays the same 5 questions, the timer survives rotation, the winner and standings are shown, Play again works |
| M3-I02 | `integration_test/friend_challenge_test.dart` | Full friend challenge between two accounts | Alice sends → plays → Bob accepts → plays the same questions → both see the winner → leaderboards and history updated → a retried upload adds nothing |
| M3-I03 | same | Declined challenge | Alice's game shows "Declined by opponent" and gives no points |
