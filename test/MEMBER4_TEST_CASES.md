# Member 4 tests: Offline Mode & Custom Quizzes

Test cases for the encrypted local database, the offline question cache, offline
scores and their upload, the local `players` table, and custom question packs.
None of them need internet or a Firebase project: SQLite runs in memory with
`sqflite_common_ffi`, and the trivia API, Firestore and the login are replaced by
fakes.

## How to run

```
flutter test                                                          # every unit and widget test
flutter test test/services test/providers test/utils                  # unit tests only
flutter test test/screens/packs                                       # pack screen widget tests
flutter test integration_test/offline_score_sync_test.dart -d <device>
```

`<device>` is the emulator id from `flutter devices` (for example `emulator-5554`).
The integration test uses the real encrypted database plugin, so it must run on
an Android emulator or phone.

Shared fakes: `test/helpers/test_database.dart` (in-memory database with the real
tables), `fake_solo_result_saver.dart`, `fake_shared_pack_store.dart`,
`fake_pack_repository.dart` and `pack_test_data.dart`.

## Unit tests: database and encryption

| ID | File | Test case | Expected result |
|---|---|---|---|
| M4-U01 | `test/services/database_key_test.dart` | First use | A random key is created and saved in secure storage |
| M4-U02 | same | Later calls | The same key is returned and not saved again |
| M4-U03 | same | App restart | The saved key is reused, so the database can still be opened |
| M4-U04 | same | Key format | 32 random bytes, different every time |
| M4-U05 | same | Secure storage fails once | The next attempt works |
| M4-U06 | `test/services/database_lifecycle_test.dart` | App hidden, paused or closed | The database is closed (locked) |
| M4-U07 | same | App inactive or resumed | The database stays open |

## Unit tests: offline question cache

| ID | File | Test case | Expected result |
|---|---|---|---|
| M4-U08 | `test/services/question_cache_test.dart` | Save questions | Saved as unused |
| M4-U09 | same | Save the same question twice | Stored once |
| M4-U10 | same | Save a question that was already played | Stays marked as used |
| M4-U11 | same | Load a question back | Text, category, difficulty, right and wrong answers unchanged |
| M4-U12 | same | Category and difficulty filter | Only matching questions are returned |
| M4-U13 | same | Take questions | They are marked as used |
| M4-U14 | same | No repeats | 5 saved questions taken as 2 + 2 + 1 are all different |
| M4-U15 | same | All questions of a category used | The category starts again |
| M4-U16 | same | Reset of one category | Other categories keep their used marks |
| M4-U17 | same | Request larger than what is left | Unused questions first, then the rest, no duplicates in one game |
| M4-U18 | same | Nothing saved | Empty list |
| M4-U19 | `test/services/cached_question_source_test.dart` | Online | The API questions are returned and saved as unused |
| M4-U20 | same | No internet | Saved questions are played and marked as used |
| M4-U21 | same | Two offline games in a row | No repeated questions |
| M4-U22 | same | No internet and nothing saved | "No saved questions for offline play" |
| M4-U23 | same | Timeout or server error | Saved questions are played; with nothing saved, the original error is shown |
| M4-U24 | same | Not enough questions, invalid settings, expired token, rate limit, unknown error | The error is shown, the cache is not used |
| M4-U25 | same | `canPlayOffline` | True only for no internet, timeout and server errors |

## Unit tests: offline scores and upload

| ID | File | Test case | Expected result |
|---|---|---|---|
| M4-U26 | `test/services/pending_score_store_test.dart` | Save a game | One `matches` row, its `match_answers`, a `players` row and a `pending_scores` row |
| M4-U27 | same | Answers and timeouts | Every answer saved; a timed-out answer has no chosen answer |
| M4-U28 | same | Same game saved twice | Queued once |
| M4-U29 | same | Pending games | All fields, oldest first |
| M4-U30 | same | Remove after upload | Leaves the queue, stays in history |
| M4-U31 | same | Failed upload | Attempts counted, last error kept |
| M4-U32 | `test/services/offline_first_solo_result_saver_test.dart` | Game id | Comes from the Firestore saver, so local and online ids match |
| M4-U33 | same | Online | Uploaded, nothing left in the queue |
| M4-U34 | same | Offline | Kept on the phone, the game still shows it as saved |
| M4-U35 | same | Upload never answers | Times out, stays queued |
| M4-U36 | same | After a successful upload | Older queued scores are uploaded too |
| M4-U37 | `test/services/score_sync_test.dart` | Sync | Every queued score is uploaded and removed |
| M4-U38 | same | Guest scores | Stay local until the same account is upgraded |
| M4-U39 | same | Failed upload | Kept and uploaded on a later sync |
| M4-U40 | same | Sync asked for during a failing sync | Runs once more and uploads |
| M4-U41 | same | Two syncs at the same time | Each score uploaded once |
| M4-U42 | same | Nothing queued | Firestore is not touched |
| M4-U43 | same | App start and reconnect | Syncs on start and when the connection comes back; ignores "no connection" events |

## Unit tests: local players table

| ID | File | Test case | Expected result |
|---|---|---|---|
| M4-U44 | `test/services/player_store_test.dart` | Guest | Saved as a guest with no points |
| M4-U45 | same | Account | Nickname and total points from the profile |
| M4-U46 | same | Profile not loaded, incomplete or for another account | Nothing saved |
| M4-U47 | same | Save again | Same row updated (nickname or points changed) |
| M4-U48 | same | Placeholder from an offline score | Replaced by the real nickname; a later offline score keeps it |
| M4-U49 | same | Recorder | Saves when the player becomes known or changes, not twice for the same data, stops after dispose |

## Unit tests: question packs

| ID | File | Test case | Expected result |
|---|---|---|---|
| M4-U50 | `test/utils/pack_validator_test.dart` | Title and description | Title required (max 50), description optional (max 200) |
| M4-U51 | same | One question | Text and all 4 options required, options all different (ignoring case and spaces), exactly one right and three wrong answers |
| M4-U52 | same | Whole pack | 1 to 50 questions, numbered errors ("Question 2: …"), no duplicate questions, all errors listed together |
| M4-U53 | `test/services/pack_repository_test.dart` | Create | Pack and questions saved in order, spaces trimmed, an invalid pack is not saved |
| M4-U54 | same | List and get | Most recently changed first, null for a missing pack |
| M4-U55 | same | Edit | Title and questions replaced, `createdAt` kept; an invalid edit changes nothing; downloaded packs can't be edited |
| M4-U56 | same | Delete | The pack's questions are deleted too |
| M4-U57 | `test/services/pack_ownership_test.dart` | Accounts sharing a phone | Each account only sees its own packs; downloads never replace your own pack; upgrading the database keeps saved packs |
| M4-U58 | `test/services/pack_sharing_test.dart` | Share | Uploaded and marked shared; a guest-made pack gets the author; only the author can share; downloaded packs can't be shared; a failed upload changes nothing |
| M4-U59 | same | Stop sharing | Online copy and shared mark removed; only the author can do it |
| M4-U60 | same | Browse and download | Other players' valid packs only; a download can't be edited; downloading again replaces the copy; never overwrites your own pack |
| M4-U61 | `test/services/shared_pack_store_test.dart` | Firestore parsing | A pack survives the trip to Firestore and back; dates are timestamps; a broken document is rejected |
| M4-U62 | `test/services/pack_question_source_test.dart` | Play a pack | All questions, pack title as category, shuffled every game, never more than asked for |

## View-model tests

| ID | File | Test case | Expected result |
|---|---|---|---|
| M4-V01 | `test/providers/pack_list_provider_test.dart` | Load | Packs listed; empty list without error; error message when the database fails |
| M4-V02 | same | Share, update, stop sharing | List updated, clear message; guests can't share; offline failure explained |
| M4-V03 | same | Delete | Removed; a shared pack also removes its online copy, and is kept if that fails |
| M4-V04 | `test/providers/pack_editor_provider_test.dart` | Edit questions | Add, replace, remove and reorder; changes are tracked |
| M4-V05 | same | Save | New pack saved with its author; invalid pack shows errors and saves nothing; editing updates the same pack |
| M4-V06 | `test/providers/shared_packs_provider_test.dart` | Browse and download | Other players' packs, downloads remembered, error when offline |

## Widget tests

| ID | File | Test case | Expected result |
|---|---|---|---|
| M4-W01 | `test/screens/packs/pack_list_screen_test.dart` | No packs | Hint and "New pack" button |
| M4-W02 | same | Packs listed | Title, question count, description, author of downloaded packs, Play button |
| M4-W03 | same | Pack menu | Own pack: Edit, Share, Delete. Downloaded pack: Delete only |
| M4-W04 | same | Delete | Asks first; Cancel keeps the pack; Delete removes it and shows a message |
| M4-W05 | same | Create a pack from the list | Title and one question written in the editor appear in the list |
| M4-W06 | `test/screens/packs/pack_editor_screen_test.dart` | Validation | Title required; a pack without questions shows the error and stays open |
| M4-W07 | same | Save | A new pack is stored for its owner and the editor closes |
| M4-W08 | same | Edit | Shows the pack and its questions; removing a question and saving updates it |
| M4-W09 | same | Leave with unsaved changes | Asks first; Keep editing stays; Discard closes without saving. No question without changes |
| M4-W10 | `test/screens/packs/pack_question_screen_test.dart` | Question form | Returns the chosen right answer; empty fields and duplicate options are rejected; editing starts with the saved question |
| M4-W11 | `test/screens/packs/shared_packs_screen_test.dart` | Shared packs | A shared pack is shown with its Download button |

## Integration test

| ID | File | Test case | Expected result |
|---|---|---|---|
| M4-I01 | `integration_test/offline_score_sync_test.dart` | Play offline, reconnect | Questions saved online are played offline through the real solo screens; the score waits in `pending_scores`; after reconnecting it is uploaded once and nothing more is sent on the next sync |
| M4-I02 | same | Upload reply lost | The upload is retried, but the server keeps one result and adds the points once |

**Auto-test script:** include `integration_test/offline_score_sync_test.dart`.

## Manual checks on the emulator

| ID | Check | Expected result |
|---|---|---|
| M4-M01 | Run the app and watch the Run console, then press Home | "Local database opened", then "Local database closed" |
| M4-M02 | Device Explorer: copy `databases/quiz_arena.db` to the PC and open it in DB Browser for SQLite | "File is not a database": the file is encrypted |
| M4-M03 | Play a solo game online, turn on airplane mode, play another game in the same category | The second game uses saved questions; the console shows "Score kept on the phone" |
| M4-M04 | Turn airplane mode off | "Uploaded 1 saved score(s)"; the game appears once in History and the points are added once |
| M4-M05 | Create, edit, reorder and delete a pack; rotate while editing | Works offline; typed text and the chosen right answer are kept after rotation |
| M4-M06 | Share a pack, then log in with a second account and download it | The pack appears "by" the first player and can be played but not edited |
