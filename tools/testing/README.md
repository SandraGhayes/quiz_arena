# Quiz Arena automated testing

Run one launcher to resolve Flutter dependencies, run the host tests, build the Android debug APK, select an Android emulator, verify an ADB install, and run integration tests. Both launchers use the same Dart runner and write the same logs and scoreboard. They can be invoked from any working directory.

## Prerequisites

| Component | Project requirement |
| --- | --- |
| Flutter and Dart | Flutter 3.44.0 or later with bundled Dart 3.13.5 or later in the 3.x series. See the SDK constraints in the project lockfile. |
| Java | JDK 17 recommended. The runner checks Java and the Java compiler for matching versions of 17 or later. |
| Android SDK | Platform 37, Build-Tools 36.0.0, Platform-Tools, Android Emulator and Android SDK Command-line Tools. The project uses AGP 9.1.1 and its Gradle 9.3.1 wrapper. |
| NDK | Install the side-by-side version selected by your Flutter SDK. The installed Flutter 3.47.6 configuration specifies 28.2.13676358. |
| System image | Use an Android phone AVD at API 24 or later. An API 36 Google APIs image is a suitable starting point. Match the image architecture to your host. |
| Host tools | Git and PowerShell 5.1 or later on Windows. Git, Bash, coreutils and util-linux on Linux. |

The Build-Tools version and JDK minimum come from the [Android Gradle plugin 9.1 compatibility table](https://developer.android.com/build/releases/agp-9-1-0-release-notes). Flutter uses its own bundled Dart SDK. See the [Flutter Android setup guide](https://docs.flutter.dev/platform-integration/android/setup) for SDK and license setup.

### Windows setup

1. Install Flutter and Git. Add the Flutter SDK's `bin` directory to your user `PATH`, then open a new PowerShell window.
2. Install JDK 17 and Android Studio. Enable hardware virtualization for the emulator. In **Tools → SDK Manager**, install the packages listed above. Use **Show Package Details** to select specific Build-Tools and NDK versions.
3. Set `ANDROID_HOME` to your Android SDK folder and `JAVA_HOME` to your JDK folder. Run `flutter config --android-sdk "$env:ANDROID_HOME"` and `flutter config --jdk-dir "$env:JAVA_HOME"` so Flutter and the runner use the same installations.
4. Run `flutter doctor --android-licenses` and accept the licenses before starting the automated run. Use `flutter doctor -v` to check setup.

### Linux setup

1. Install Flutter and add its `bin` directory to `PATH`. Install Git, Bash, coreutils, util-linux, JDK 17 and Android Studio through your normal host setup.
2. Enable virtualization, verify your user can access `/dev/kvm`, and install the packages above in Android Studio's SDK Manager.
3. Export `ANDROID_HOME` and `JAVA_HOME`. Run `flutter config --android-sdk "$ANDROID_HOME"` and `flutter config --jdk-dir "$JAVA_HOME"`.
4. Run `flutter doctor --android-licenses` and accept the licenses. Use `flutter doctor -v` to check setup.

### Configure an emulator

Open **Tools → Device Manager → Create Virtual Device** in Android Studio. Pick a phone profile and install a compatible system image. Start it manually once to confirm it can boot with hardware acceleration. Use a testing AVD whose installed Quiz Arena APK can be replaced during a run.

The runner checks ADB for local emulator IDs in sorted order and verifies that the emulator console, Android boot and package manager are ready. Physical devices are ignored. When no eligible emulator becomes ready, it tries configured AVD names in sorted order within the boot budget. It launches new emulators headlessly and uses their reported console port to identify the corresponding ADB device. An explicit device ID selects only that running emulator. An explicit AVD name allows reuse or launch of that AVD.

The runner closes the emulator process it starts and leaves pre-existing emulators running. It starts new emulators with snapshots disabled and preserves AVD data. The ADB installation uses `install -r`, and Flutter installs each integration test's own entry point without uninstalling the app afterwards. A test build can remain installed when an existing emulator is reused.

## Run the suite

### Windows commands

Run these from the repository root.

```powershell
.\tools\testing\run_all_tests.ps1
.\tools\testing\run_all_tests.ps1 -Avd "Pixel_API_36"
.\tools\testing\run_all_tests.ps1 -Device "emulator-5554" -BootTimeout 420 -TestTimeout 45
```

### Linux commands

Run these from the repository root.

```bash
bash tools/testing/run_all_tests.sh
bash tools/testing/run_all_tests.sh --avd "Pixel_API_36"
bash tools/testing/run_all_tests.sh --device "emulator-5554" --boot-timeout 420 --test-timeout 45
```

The default boot timeout is 300 seconds, and the default timeout for each Flutter test invocation is 30 minutes. First-time dependency downloads and Android builds may take longer than later runs. Use one runner per checkout to avoid sharing Flutter and Gradle build outputs across runs.

### Individual tests and regression testing

From the repository root, run the commands below after dependency setup. Replace `emulator-5554` with an emulator shown by `adb devices`. [Flutter integration test documentation](https://docs.flutter.dev/testing/integration-tests)

```text
flutter test
flutter test test/utils/validators_test.dart
flutter test --no-uninstall -d emulator-5554 integration_test/solo_game_test.dart
```

After changing app behavior, run the affected test for quick feedback. Then run the full launcher to check the regression suite and compare its scoreboard with the previous run. New `*_test.dart` files under `test/` and `integration_test/` are included automatically. Keep new integration tests on fakes and fixtures so the automated run stays independent of production services.

The integration suites use fakes and fixtures, including mocked account workflows. Firebase emulators are unnecessary. The debug APK is installed for verification, and only Flutter integration entry points are launched.

## Results and exit codes

Each run writes the following files under `test_results/<timestamp>_<suffix>/`.

- `scoreboard.md` to copy into the project report.
- `test_summary.csv` for spreadsheet import and `test_summary.json` for test names, IDs, durations, stage outcomes and emulator details.
- `environment.log`, `build.log`, `installation.log`, `unit_widget_tests.log` and one log per integration suite under `integration_tests/`.
- `emulator.log` when the runner starts an AVD, and `android_logcat.log` for recent Quiz Arena startup and crash messages.

**Skipped** is an outcome reported by Flutter. **Unexecuted** means a prerequisite blocked the suite or the runner lacked a complete test report. A suite can also report **Failed**, **Timed out** or **Interrupted**. `N/A` means a count was unavailable. `>=` gives a known subtotal when some case counts are unavailable. Suite logs contain Flutter's underlying error messages. Review diagnostics before sharing them outside the team.

Exit code `0` means all mandatory stages and suites passed. Exit code `1` means a failure or incomplete run. A handled interruption exits with `130`. The JSON report records per-command exit codes for the stages and suites that ran.

## Common problems

| Symptom | What to check |
| --- | --- |
| Flutter or Java version check fails | Check which Flutter is on `PATH`. Confirm the bundled Dart meets the lockfile constraint and that `flutter config --jdk-dir` points at a JDK. |
| Android build rejects SDK or licenses | Use SDK Manager to verify Platform 37, Build-Tools 36.0.0 and the Flutter-selected NDK. Run `flutter doctor --android-licenses`. If a build plugin needs an additional SDK component, Gradle names it in `build.log`. |
| AVD missing or offline | Verify the AVD and installed image in Device Manager. Start it there to diagnose virtualization or graphics issues, then rerun. Increase the boot timeout for a slow cold boot. |
| ADB installation fails | Inspect `installation.log` for storage, ABI or debug signing errors. For a signing conflict, use a clean testing AVD or remove the conflicting app yourself if its data can be discarded. |
| A Flutter suite fails before reporting cases | Open its log for compilation, initialization or device errors. Reproduce it with the individual command above once the environment is ready. |
| Debug build is slow or a suite times out | Check the relevant log for stalled downloads or emulator startup. First runs need network access for Flutter, Pub and Gradle dependencies. Increase the suite timeout if needed. |

## Packaging

Distribute the project checkout with `tools/testing/`, `test/`, `integration_test/`, their fixtures and fakes, `pubspec.yaml`, `pubspec.lock`, and the tracked app and Android build files. Flutter restores its generated Gradle wrapper files when needed. Install SDKs, JDKs and system images on the test host. Keep local properties, credentials, caches, builds and `test_results/` out of the distribution.
