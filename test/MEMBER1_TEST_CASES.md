# Member 1 account test plan

Use this list and the results below in the project report's test plan and scoreboard. The ordinary account tests use local test doubles and run without internet or Firebase credentials.

| ID | Area | Test file | Expected behavior |
| --- | --- | --- | --- |
| M1-U01 | Account validation | [account_validators_test.dart](utils/account_validators_test.dart) | Accept valid credentials and nickname boundaries. Reject malformed email, short signup passwords, mismatched confirmation, and out-of-range nicknames. |
| M1-U02 | Profile model | [user_profile_test.dart](models/user_profile_test.dart) | Read a valid profile and its timestamp. Use safe defaults for malformed data and require a matching lowercase nickname. |
| M1-U03 | Profile repository validation | [user_service_test.dart](services/user_service_test.dart) | Reject an invalid nickname before accessing Firestore. |
| M1-U04 | Authentication ViewModel | [auth_provider_test.dart](providers/auth_provider_test.dart) | Block a taken nickname, handle a duplicate email, and show the correct login and network errors. |
| M1-U05 | ProfileProvider | [profile_provider_test.dart](providers/profile_provider_test.dart) | Clear state between sessions, ignore stale responses and repeated requests, and distinguish permission errors from a missing profile. |
| M1-W01 | Splash and session routing | [app_startup_test.dart](app_startup_test.dart) | Display the app logo and loading state, handle initialization failure and retry, and route based on the session. |
| M1-W02 | Login and guest access | [login_screen_test.dart](screens/user_account/login_screen_test.dart) | Open signup and password recovery, allow guest login with empty fields, block repeat taps, and show the guest logout warning. |
| M1-W03 | Signup and guest upgrade | [sign_up_screen_test.dart](screens/user_account/sign_up_screen_test.dart) | Reach Profile after registration, keep the same guest UID after upgrade, and leave the current guest signed in after an upgrade conflict. |
| M1-W04 | Password recovery | [forget_password_screen_test.dart](screens/user_account/forget_password_screen_test.dart) | Validate input, show connection errors, and use the same confirmation for known and unknown accounts. |
| M1-W05 | Profile and nickname editing | [profile_screen_test.dart](screens/user_account/profile_screen_test.dart) | Display profile details, keep email read-only, handle rename errors and save a valid edit. |
| M1-W06 | Logout | [app_startup_test.dart](app_startup_test.dart) and [login_screen_test.dart](screens/user_account/login_screen_test.dart) | Cancel or confirm logout, handle a failed request, and return to Login after success. |
| M1-W07 | Profile completion | [complete_profile_screen_test.dart](screens/user_account/complete_profile_screen_test.dart) | Retry saving the profile without recreating the account after registration or linking. |
| M1-W08 | Themes and screen sizes | [account_layout_test.dart](screens/user_account/account_layout_test.dart) | Open Signup on a small phone in both themes and reach the Edit Profile save button at phone and tablet widths. |
| M1-I01 | Registered account journey | [account_workflows_test.dart](../integration_test/account_workflows_test.dart) | Sign up, open Profile, rename, log out, sign in, and see the saved nickname. |
| M1-I02 | Guest account journey | [account_workflows_test.dart](../integration_test/account_workflows_test.dart) | Enter as a guest, upgrade from Profile, and keep the same UID and signed-in session. |

## Run

```text
flutter test
flutter analyze
flutter test -d <android-device-id> integration_test/account_workflows_test.dart
```

Include the last command in the team’s consolidated ADB runner. The runner, packaged README, and generated result logs are shared deliverables.

## Execution results

| Check | Passed | Failed | Notes |
| --- | ---: | ---: | --- |
| Full Flutter unit and widget suite | 440 | 0 | All cases ran. |
| Account journeys in the Flutter host runner | 2 | 0 | Both journeys used the same test doubles as the Android target. |
| Account journeys on the Android emulator | 2 | 0 | Both cases passed on the Small Phone emulator using the debug APK. No Firebase backend was needed. |
| Static analysis | — | — | No findings in Member 1 files. Two existing informational lints in the trivia API remain. |

