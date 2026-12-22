# Member 5 tests: App Design, Voice & Notifications

Test cases for the theme and settings, the Home screen and daily challenge, voice
(read aloud and answer by voice) and notifications. None of them need internet,
a Firebase project, a microphone or notification permission: the voice and
notification systems, the play history and the storage are fakes.

## How to run

```
flutter test                                     # every unit and widget test
flutter test test/theme test/models test/services test/providers   # no widgets
flutter test test/screens/home test/screens/settings test/screens/voice
flutter test test/theme/no_hard_coded_style_test.dart              # the style guard
flutter test integration_test/daily_voice_notification_test.dart -d <device>
```

`<device>` is the emulator id from `flutter devices` (for example `emulator-5554`).

Shared fakes: `test/helpers/home_fakes.dart` (play history, daily store),
`test/helpers/voice_fakes.dart` (`FakeTts`, `FakeSpeech`),
`test/helpers/notification_fakes.dart` (`FakeNotificationService`,
in-memory state store) and `test/helpers/memory_settings_store.dart`.

What is **not** covered here, because it needs a real phone: the Android
permission dialogs, the real text-to-speech voice, the real microphone, and a
notification appearing while the app is closed. See "Manual checks" at the end.

## Unit tests: theme and settings

| ID | File | Test case | Expected result |
|---|---|---|---|
| M5-U01 | `test/theme/app_theme_test.dart` | Light and dark themes | Both are Material 3, have the right brightness, come from one seed but have different colours |
| M5-U02 | same | Text styles | Headings are bold in the theme, so no screen sets a weight |
| M5-U03 | same | `AppSpacing` | Sizes grow from xs to xxl; `copyWith` and `lerp` work; a screen reads the spacing from its theme, and a bare `MaterialApp` falls back to the standard one |
| M5-U04 | same | `Breakpoints` | A narrow portrait phone is not wide; a tablet and a phone in landscape are; exactly 600 wide counts as wide |
| M5-U05 | `test/models/app_settings_test.dart` | `AppSettings` | Documented defaults, `copyWith` changes only the given fields, equality, `reminderTime` from minutes after midnight |
| M5-U06 | `test/services/settings_store_test.dart` | `PreferencesSettingsStore` | Empty store gives defaults, saved settings come back after a restart, an unknown theme name falls back to "system", out-of-range numbers are brought back into range |
| M5-U07 | `test/providers/settings_provider_test.dart` | `SettingsProvider` | Starts in the saved mode, an unreadable store gives defaults, a change notifies once and saves, the same value does nothing, a failed save keeps the change and raises a flag, speech rate stays between 0 and 1, reminder time is kept as minutes |
| M5-U08 | `test/services/switchable_sound_service_test.dart` | Sound effects setting | Plays while on, silent while off, follows the setting as it changes |
| M5-G01 | `test/theme/no_hard_coded_style_test.dart` | **Style guard** | No file in `lib/screens` or `lib/providers` writes a colour, a text style, a fixed gap, a fixed width or a corner radius by hand. The failure names the file and line |

## Unit tests: Home and daily challenge

| ID | File | Test case | Expected result |
|---|---|---|---|
| M5-U10 | `test/services/streak_calculator_test.dart` | Streak | No games gives no streak; days in a row ending today are counted; nothing yet today keeps yesterday's streak; a missed day breaks it but keeps the best; many games on one day count once; 23:50 and 00:10 are different days; future dates ignored; month, year and daylight-saving changes |
| M5-U11 | `test/services/play_history_source_test.dart` | Play history | A new player has no games; only this player's games, newest first; friend challenge attempts count as games |
| M5-U12 | `test/models/daily_challenge_test.dart` | `DailyChallenge.forDay` | The same day gives the same category for every player; the order of the list does not matter; the category moves on every day and cycles; an empty list means "any"; 10 questions |
| M5-U13 | `test/services/daily_challenge_store_test.dart` | "Done today" flag | Not done until marked, survives a restart, tomorrow is open again, each player on a shared phone has their own flag |
| M5-U14 | `test/providers/home_provider_test.dart` | `HomeProvider` | New player: no streak, open challenge; streak from the history; category from the list; unreadable history says so; unreadable or unwritable done flag is handled; refresh notifies when it starts and ends |

## Unit tests: voice

| ID | File | Test case | Expected result |
|---|---|---|---|
| M5-U20 | `test/services/voice_answer_parser_test.dart` | `VoiceAnswerParser` | "option b", a letter alone is **not** accepted, "the third one", the exact answer, case and punctuation ignored, chatty words, near spellings, long answers in part, "and" for "&", numbers said as words; an unclear, shared or hidden answer is **not** guessed; nothing heard gives no answer |
| M5-U21 | `test/services/voice_command_parser_test.dart` | `VoiceCommandParser` | Each command phrase is understood ("solo", "pass and play", "daily challenge", "settings", "dark mode", ...), ignoring case; part of a word does not match; two different requests at once give null |
| M5-U22 | `test/providers/voice_provider_test.dart` | Read aloud | The question and every answer with its letter; reads only when "read aloud" is on, except from the speaker button; uses the speech rate; a new question replaces the old reading; says so when the phone has no voice |
| M5-U23 | same | Answer by voice | Position or text gives the answer; reading stops before listening; "heard nothing", "not an answer" and "no microphone permission" give their own messages; a second press does nothing; `stop` ends reading or listening; no notification after dispose |
| M5-U24 | `test/services/speech_service_test.dart` | `SpeechToTextService` | A short answer that arrives after the microphone closed is kept; long wait for the first words, short pause after them; partial words used when the microphone closes; an error or a time-out with nothing heard gives null |

## Unit tests: notifications

| ID | File | Test case | Expected result |
|---|---|---|---|
| M5-U30 | `test/services/notification_planner_test.dart` | A friend sends a challenge | A new pending challenge for me is announced (with the category if there is one); one I sent, or one already accepted, is not; never twice; two give different ids; silent when the setting is off |
| M5-U31 | same | First look at the challenges | A phone that never saw this player's list only remembers it, with no burst of old notifications; after a restart a challenge that arrived meanwhile is shown |
| M5-U32 | same | A challenge result is ready | Announced when my friend finishes after me ("You beat ...", "... won this time", tie); not when my own score finished it; not twice; other players' challenges ignored; each kind can be turned off |
| M5-U33 | same | Daily reminder | Today at the chosen time if still ahead, otherwise tomorrow; tomorrow when the challenge is done; exactly the time means tomorrow; month and year change; off means none |
| M5-U34 | same | Streak reminder | Tonight at 20:00 with a streak and nothing played today; none after 20:00; tomorrow night if today was played; none without a streak or when off; both reminders together |
| M5-U35 | same | `NotificationTarget` | The three payloads (`challenge:<id>`, `daily`, `streak`) round-trip; unknown or empty give null |
| M5-U36 | `test/providers/notification_coordinator_test.dart` | Start and permission | Service started once; permission asked once, not again on a later run or when already allowed; "blocked" is remembered; nothing asked when every kind is off; asked again when a kind is turned on |
| M5-U37 | same | Challenges and reminders | New challenge shown and remembered; first list of a new install silent; result shown; turned-off kinds silent; stops watching when told; reminders planned from the Home numbers, moved after a game, cancelled when turned off or at sign-out; same numbers do not plan again |
| M5-U38 | same | Taps | A tap opens the screen it is about; one that started the app waits for the Home screen; delivered once; held while no screen is up; an unknown payload does nothing; the test notification shows |

## Widget tests

| ID | File | Test case | Expected result |
|---|---|---|---|
| M5-W01 | `test/app_theme_mode_test.dart` | Theme from the first screen | The saved dark or light mode is used from the first frame, "system" follows the device, a change restyles the open app, the app starts without settings |
| M5-W02 | `test/screens/settings/settings_screen_test.dart` | Settings | Saved theme shown as selected; tapping Dark or Light restyles the whole app; the choice is still there after a restart; sound switch; warning when choices cannot be saved; fits a phone on its side |
| M5-W03 | `test/screens/settings/voice_settings_test.dart` | Voice settings | Read aloud starts off; answer by voice can be turned off; reading speed shown as a word and changed with the slider |
| M5-W04 | `test/screens/settings/notification_settings_test.dart` | Notification settings | Every kind has a saved switch; the reminder time is shown, changed and can be cancelled, and cannot be changed when the reminder is off; warning when the phone blocks notifications; test button shows a notification; works without the notification system |
| M5-W05 | `test/screens/home/home_screen_test.dart` | Layouts | Phone: bottom bar, no rail; tablet and phone on its side: side rail; streak beside the modes on a tablet; the four tabs are named; large text and a 320 px phone do not overflow |
| M5-W06 | same | Content and navigation | Four ways to play; "Guest" greeting; streak and the "start a streak" prompt; unreadable history says so; open or done daily card; Play, Pass & Play and Settings open their screens; the streak is read again after coming back; rotation keeps the tab |
| M5-W07 | same | Voice commands on Home | No microphone without a voice provider; each command opens its screen or changes the tab or theme; a finished daily challenge says so; an unknown phrase or silence shows a message and changes nothing |
| M5-W08 | `test/screens/home/notification_wiring_test.dart` | Notifications on Home | A friend's challenge is shown; guests get none; reminders are planned when Home opens; tapping opens the challenge or the daily setup (not a finished one); a tap that started the app opens once Home is up; a tap from inside a game returns to a clean stack first; leaving Home cancels the reminders |
| M5-W09 | `test/screens/voice/voice_bar_test.dart` | Voice bar | Hidden without voice; reads by itself when read aloud is on; speaker and microphone buttons and their states; understood, not understood and silent answers; buttons off after the answer; reading stops on answer, on leaving and in the background; letters A-D on every answer, following 50/50 |
| M5-W10 | `test/screens/pass_and_play/voice_question_view_test.dart` | Shared question view | Reads and takes a spoken answer; without voice it is unchanged |
| M5-W11 | `test/screens/solo/daily_setup_test.dart` | Daily setup | Shows the category and only a start button; asks for 10 questions of that category; reports once when finished |
| M5-W12 | `test/screens/solo/rotation_test.dart` | Rotation | Turning the phone in the middle of a question keeps the question, the answers and the timer |
| M5-W13 | `test/screens/layout_sweep_test.dart` | **Layout sweep** | Solo setup, question, answered question and results, pass-and-play setup and question, and the challenge list: on a 320 px phone, on that phone in dark mode with double text, on a phone on its side and on a tablet in dark mode, nothing overflows and the main button can be scrolled to |

## Integration test

| ID | File | Test case | Expected result |
|---|---|---|---|
| M5-I01 | `integration_test/daily_voice_notification_test.dart` | Reminder tap, daily challenge, answers by voice | The app is started by tapping the daily reminder and opens on the daily challenge; Start asks for 10 questions; each question is answered by saying the answer; the results show; the challenge is marked as done for that player. **Whoever builds the adb auto-test script:** include this file |

## Manual checks (on a real phone or emulator)

Do these once before the demo; the tests above cannot show them.

1. **Notifications:** Settings, "Send a test notification". Allow the permission when asked. The notification appears; tapping it opens Home.
2. **Reminder with the app closed:** set the daily reminder a few minutes ahead, close the app (swipe it away), wait. The reminder appears, and tapping it opens the daily challenge. It can be a few minutes late.
3. **Friend challenge:** with two phones, send a challenge to the second. The second phone shows a notification while the app is open or in the background; tapping it opens the challenge. (Not while the app is swiped away: there is no server to push it.)
4. **Read aloud:** Settings, turn on "Read questions aloud". Start a solo game: the question and the answers A to D are spoken.
5. **Answer by voice:** press the microphone, say "option B" or the answer. The answer is chosen. Say something unrelated: the message "I heard ..., but that is not one of the answers." appears and nothing is chosen.
6. **Voice command:** on Home, press the microphone in the top bar, say "dark mode". The app turns dark and the choice is still there after restarting.
7. **Layouts:** turn the phone on its side (side rail instead of the bottom bar); on a tablet or the tablet emulator, check Home, Settings and a game.
