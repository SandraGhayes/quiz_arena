import 'dart:async';
import 'dart:convert';
import 'dart:io';

const appId = 'com.quizarena.quiz_arena';
const minAndroidApi = 24;
const buildTools = '36.0.0'; // AGP 9.1.1 default.
const probeTimeout = Duration(seconds: 8);
const stageTimeout = Duration(minutes: 30);

String joinPath(Iterable<String> parts) => parts.join(Platform.pathSeparator);

String redact(String text) => text
    .replaceAll(RegExp(r'AIza[A-Za-z0-9_-]{35}'), '[redacted API key]')
    .replaceAll(
      RegExp(r'(?:Bearer|Basic)\s+[^\s",]+', caseSensitive: false),
      '[redacted authorization]',
    )
    .replaceAllMapped(
      RegExp(
        r'((?:api[-_]?key|access[-_]?token|refresh[-_]?token|password|secret)["\s]*[:=]\s*["]?)[^\s",&]+',
        caseSensitive: false,
      ),
      (match) => '${match[1]}[redacted]',
    )
    .replaceAllMapped(
      RegExp(r'(https?://)[^/\s@]+:[^/\s@]+@'),
      (match) => '${match[1]}[redacted]@',
    );

Future<void> main(List<String> args) async {
  try {
    final options = Options.parse(args);
    if (options == null) {
      stdout.writeln(
        'Usage: run_all_tests.sh [--avd NAME | --device emulator-NNNN] '
        '[--boot-timeout SECONDS] [--test-timeout MINUTES]',
      );
      return;
    }
    final root = File.fromUri(Platform.script).parent.parent.parent;
    final runner = Runner(root, options);
    exitCode = await runner.run();
  } catch (error) {
    stderr.writeln(redact(error.toString()));
    exitCode = 1;
  }
}

class Options {
  Options(this.avd, this.device, this.bootTimeout, this.testTimeout);

  final String? avd;
  final String? device;
  final Duration bootTimeout;
  final Duration testTimeout;

  static Options? parse(List<String> args) {
    if (args.length == 1 && args.single == '--help') return null;
    final values = <String, String>{};
    const allowed = {'--avd', '--device', '--boot-timeout', '--test-timeout'};
    for (var i = 0; i < args.length; i += 2) {
      final key = args[i];
      if (!allowed.contains(key) ||
          values.containsKey(key) ||
          i + 1 == args.length ||
          args[i + 1].startsWith('--') ||
          args[i + 1].isEmpty) {
        throw FormatException(
          'Invalid option or missing value: $key. See the testing README.',
        );
      }
      values[key] = args[i + 1];
    }
    final avd = values['--avd'];
    final device = values['--device'];
    if (avd != null && device != null) {
      throw const FormatException(
        'Specify either an AVD name or an emulator ID.',
      );
    }
    if (device != null && !RegExp(r'^emulator-\d+$').hasMatch(device)) {
      throw const FormatException(
        'Device ID must have the form emulator-NNNN.',
      );
    }
    int timeout(String key, int fallback, int max) {
      final value = int.tryParse(values[key] ?? '$fallback');
      if (value == null || value < 1 || value > max) {
        throw FormatException('$key must be an integer from 1 to $max.');
      }
      return value;
    }

    return Options(
      avd,
      device,
      Duration(seconds: timeout('--boot-timeout', 300, 3600)),
      Duration(minutes: timeout('--test-timeout', 30, 180)),
    );
  }
}

class CommandResult {
  CommandResult(this.code, this.text, {this.timedOut = false});
  final int code;
  final String text;
  final bool timedOut;
  bool get ok => code == 0 && !timedOut;
}

class SuiteResult {
  SuiteResult(this.name, this.log);
  final String name;
  final String log;
  final report = TestReport();
  String status = 'Unexecuted';
  String? detail;
  int? code;
  int? durationMs;

  Map<String, Object?> toJson() => {
    'suite': name,
    'status': status,
    'exitCode': code,
    'durationMs': durationMs,
    ...report.counts,
    'detail': detail,
    'log': log,
    'tests': report.tests.values
        .where((test) => test['hidden'] != true)
        .toList(),
  };
}

/// Flutter --machine emits package:test JSON events alongside tool output.
class TestReport {
  final suites = <int, String>{};
  final tests = <int, Map<String, Object?>>{};
  bool finished = false;
  bool? success;
  bool harnessFailed = false;

  void read(String line) {
    if (!line.startsWith('{')) return;
    final Object? event;
    try {
      event = jsonDecode(line);
    } on FormatException {
      return;
    }
    if (event is! Map<String, dynamic>) return;
    switch (event['type']) {
      case 'suite':
        final info = event['suite'];
        if (info is! Map<String, dynamic>) return;
        final id = info['id'];
        if (id is int) suites[id] = '${info['path']}';
      case 'testStart':
        final info = event['test'];
        if (info is! Map<String, dynamic>) return;
        final id = info['id'];
        if (id is! int) return;
        tests[id] = {
          'id': id,
          'name': info['name'],
          'file': suites[info['suiteID']],
          'synthetic':
              info['line'] == null &&
              (('${info['name']}').startsWith('loading ') ||
                  ('${info['name']}').endsWith('(setUpAll)') ||
                  ('${info['name']}').endsWith('(tearDownAll)')),
          'status': 'Unexecuted',
          'startedMs': event['time'],
        };
      case 'testDone':
        final test = tests[event['testID']];
        if (test == null) return;
        test['hidden'] = event['hidden'];
        final started = test.remove('startedMs');
        final ended = event['time'];
        if (started is int && ended is int) {
          test['durationMs'] = ended - started;
        }
        test['status'] = event['skipped'] == true
            ? 'Skipped'
            : event['result'] == 'success'
            ? 'Passed'
            : 'Failed';
        if (test['synthetic'] == true && test['status'] == 'Failed') {
          harnessFailed = true;
        }
      case 'done':
        finished = true;
        success = event['success'] == true;
    }
  }

  Map<String, int?> get counts {
    // A partial stream cannot establish how many cases were never discovered.
    final known = tests.values.where(
      (test) => test['hidden'] != true && test['synthetic'] != true,
    );
    int? count(String status) => finished || known.isNotEmpty
        ? known.where((test) => test['status'] == status).length
        : null;
    return {
      'total': finished && !harnessFailed ? known.length : null,
      'passed': count('Passed'),
      'failed': count('Failed'),
      'skipped': count('Skipped'),
      'unexecuted': finished && !harnessFailed ? count('Unexecuted') : null,
    };
  }
}

class Runner {
  Runner(this.root, this.options);

  final Directory root;
  final Options options;
  final started = DateTime.now();
  final elapsed = Stopwatch()..start();
  final stages = <String, Map<String, Object?>>{};
  final androidSuites = <SuiteResult>[];
  final hostSuite = SuiteResult(
    'Unit and widget tests',
    'unit_widget_tests.log',
  );
  final environment = <String, String>{
    'FLUTTER_SUPPRESS_ANALYTICS': 'true',
    'CI': 'true',
  };
  late final Directory results;
  late final String flutterSnapshot;
  late final String adb;
  late final String emulator;
  late final String compileSdk;
  late final Directory flutterRoot;
  final flutterConfig = <String, String>{};
  String? serial;
  String? avdName;
  int? androidApi;
  bool launchedEmulator = false;
  bool interrupted = false;
  Process? ownedEmulator;
  bool ownedExited = false;
  Process? activeCommand;
  final emulatorStreams = <StreamSubscription<String>>[];
  final signalSubscriptions = <StreamSubscription<ProcessSignal>>[];

  String project(String path) => joinPath([root.path, ...path.split('/')]);
  File logfile(String path) =>
      File(joinPath([results.path, ...path.split('/')]));

  void log(String name, String message) {
    final file = logfile(name);
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('${redact(message)}\n', mode: FileMode.append);
  }

  Future<Process> spawn(String executable, List<String> args) => Process.start(
    Platform.isWindows ? executable : 'setsid',
    Platform.isWindows ? args : [executable, ...args],
    workingDirectory: root.path,
    environment: environment,
  );

  Future<void> stopTree(Process process) async {
    try {
      if (Platform.isWindows) {
        await Process.run('taskkill.exe', [
          '/PID',
          '${process.pid}',
          '/T',
          '/F',
        ]).timeout(probeTimeout);
      } else {
        await Process.run('/bin/kill', [
          '-TERM',
          '--',
          '-${process.pid}',
        ]).timeout(probeTimeout);
        await Future<void>.delayed(const Duration(seconds: 2));
        await Process.run('/bin/kill', [
          '-KILL',
          '--',
          '-${process.pid}',
        ]).timeout(probeTimeout);
      }
    } on Exception {
      process.kill(ProcessSignal.sigkill);
    }
  }

  Stream<String> lines(Stream<List<int>> stream) => stream
      .transform(const Utf8Decoder(allowMalformed: true))
      .transform(const LineSplitter());

  Future<CommandResult> command(
    String executable,
    List<String> args, {
    String? logName,
    Duration timeout = probeTimeout,
    bool capture = false,
    void Function(String)? onStdout,
    bool cleanup = false,
  }) async {
    if (interrupted && !cleanup) return CommandResult(130, 'Interrupted.');
    final transcript = StringBuffer();
    final file = logName == null ? null : logfile(logName);
    file?.parent.createSync(recursive: true);
    final sink = file?.openWrite(mode: FileMode.append);
    final subscriptions = <StreamSubscription<String>>[];
    Process? process;
    var timedOut = false;
    try {
      sink?.writeln('\n> ${redact([executable, ...args].join(' '))}');
      process = await spawn(executable, args);
      unawaited(process.stdin.close());
      if (!cleanup) activeCommand = process;
      if (interrupted && !cleanup) unawaited(stopTree(process));
      Future<void> drain(Stream<List<int>> stream, {required bool isStdout}) {
        final completed = Completer<void>();
        subscriptions.add(
          lines(stream).listen((raw) {
            final line = redact(raw);
            sink?.writeln(line);
            if (capture) transcript.writeln(line);
            if (isStdout) onStdout?.call(line);
          }, onDone: completed.complete),
        );
        return completed.future;
      }

      final output = Future.wait([
        drain(process.stdout, isStdout: true),
        drain(process.stderr, isStdout: false),
      ]);
      final running = process;
      final code = await running.exitCode.timeout(
        timeout,
        onTimeout: () async {
          timedOut = true;
          await stopTree(running);
          return 124;
        },
      );
      await output.timeout(
        probeTimeout,
        onTimeout: () async {
          timedOut = true;
          return <void>[];
        },
      );
      sink?.writeln(
        timedOut ? 'Timed out. Command limit: $timeout.' : 'Exit code: $code',
      );
      return CommandResult(
        timedOut ? 124 : code,
        transcript.toString(),
        timedOut: timedOut,
      );
    } on ProcessException catch (error) {
      final message = redact(error.message);
      sink?.writeln(message);
      return CommandResult(127, message);
    } finally {
      if (activeCommand == process) activeCommand = null;
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
      await sink?.close();
    }
  }

  Future<CommandResult> flutter(
    List<String> args, {
    String? logName,
    Duration timeout = stageTimeout,
    bool capture = false,
    void Function(String)? onStdout,
  }) => command(
    Platform.resolvedExecutable,
    [
      '--packages=${joinPath([flutterRoot.path, 'packages', 'flutter_tools', '.dart_tool', 'package_config.json'])}',
      flutterSnapshot,
      ...args,
    ],
    logName: logName,
    timeout: timeout,
    capture: capture,
    onStdout: onStdout,
  );

  Future<CommandResult> device(
    String id,
    List<String> args, {
    String? logName,
    Duration timeout = probeTimeout,
    bool capture = true,
    bool cleanup = false,
  }) => command(
    adb,
    ['-s', id, ...args],
    logName: logName,
    timeout: timeout,
    capture: capture,
    cleanup: cleanup,
  );

  Future<bool> stage(
    String name,
    String logName,
    Future<int> Function() action,
  ) async {
    final watch = Stopwatch()..start();
    stdout.writeln(name);
    var code = 1;
    try {
      code = interrupted ? 130 : await action();
    } catch (error) {
      log(logName, error.toString());
      stderr.writeln(redact(error.toString()));
    }
    stages[name] = {
      'status': code == 0
          ? 'Passed'
          : code == 124
          ? 'Timed out'
          : 'Failed',
      'exitCode': code,
      'durationMs': watch.elapsedMilliseconds,
      'log': logName,
    };
    return code == 0;
  }

  void blockedStage(String name, String logName, String reason) {
    log(logName, reason);
    stages[name] = {'status': 'Unexecuted', 'detail': reason, 'log': logName};
  }

  Future<void> suite(SuiteResult result, List<String> args) async {
    stdout.writeln('Testing ${result.name}');
    final watch = Stopwatch()..start();
    final output = await flutter(
      ['test', '--no-pub', '--machine', ...args],
      logName: result.log,
      timeout: options.testTimeout,
      onStdout: result.report.read,
    );
    result.code = output.code;
    result.durationMs = watch.elapsedMilliseconds;
    final report = result.report;
    if (interrupted) {
      result.status = 'Interrupted';
    } else if (output.timedOut) {
      result.status = 'Timed out';
    } else if ((report.counts['failed'] ?? 0) > 0) {
      result.status = 'Failed';
    } else if (!report.finished ||
        report.tests.isEmpty ||
        report.harnessFailed ||
        report.counts['total'] == 0) {
      result.status = 'Unexecuted';
      result.detail = 'No complete Flutter test results. See the suite log.';
    } else if (!output.ok || report.success != true) {
      result.status = 'Failed';
    } else if (report.counts['passed'] == 0) {
      result.status = 'Skipped';
    } else {
      result.status = 'Passed';
    }
    if (result.detail case final detail?) log(result.log, detail);
  }

  void blockSuite(SuiteResult result, String reason) {
    result.detail = reason;
    log(result.log, 'Unexecuted. $reason');
  }

  Future<int> validateFlutter() async {
    // The launchers use Flutter's bundled Dart. Invoke the same tool snapshot as
    // the Flutter launchers so arguments go directly to Dart on both systems.
    final cache = File(Platform.resolvedExecutable).parent.parent.parent;
    flutterRoot = cache.parent.parent;
    environment['FLUTTER_ROOT'] = flutterRoot.path;
    flutterSnapshot = joinPath([cache.path, 'flutter_tools.snapshot']);
    if (!File(flutterSnapshot).existsSync()) {
      throw StateError(
        'Initialize the Flutter SDK with flutter --version and retry.',
      );
    }
    final version = await flutter(
      ['--version', '--machine'],
      logName: 'environment.log',
      timeout: const Duration(minutes: 2),
      capture: true,
    );
    if (!version.ok) return version.code;
    final flutterVersion = RegExp(r'"frameworkVersion"\s*:\s*"([^"]+)"')
        .firstMatch(version.text)
        ?.group(1);
    bool atLeast(String version, int minimum) {
      final match = RegExp(r'^(\d+)\.(\d+)\.(\d+)').firstMatch(version);
      if (match == null) return false;
      final components = [for (var i = 1; i <= 3; i++) int.parse(match[i]!)];
      return components[0] * 1000000 + components[1] * 1000 + components[2] >=
          minimum;
    }

    final dartVersion = Platform.version.split(' ').first;
    log('environment.log', 'Bundled Dart: $dartVersion');
    if (!atLeast(flutterVersion ?? '', 3044000) ||
        !dartVersion.startsWith('3.') ||
        !atLeast(dartVersion, 3013005)) {
      throw StateError(
        'Install Flutter 3.44.0 or later with bundled Dart >=3.13.5 <4.0.0.',
      );
    }
    return 0;
  }

  Future<int> validateAndroid() async {
    final config = await flutter(['config', '--list'], capture: true);
    if (!config.ok) {
      throw StateError(
        'Could not read Flutter configuration. ${config.text.trim()}',
      );
    }
    for (final match in RegExp(
      r'^\s*(android-sdk|jdk-dir): (.+)$',
      multiLine: true,
    ).allMatches(config.text)) {
      final value = match[2]!.trim();
      if (value != '(Not set)' && value != 'null') {
        flutterConfig[match[1]!] = value;
      }
    }
    final env = Platform.environment;
    final suffix = Platform.isWindows ? '.exe' : '';
    final sdkPath =
        flutterConfig['android-sdk'] ??
        env['ANDROID_HOME'] ??
        env['ANDROID_SDK_ROOT'] ??
        (Platform.isWindows
            ? joinPath([env['LOCALAPPDATA'] ?? '', 'Android', 'Sdk'])
            : joinPath([env['HOME'] ?? '', 'Android', 'Sdk']));
    final sdk = Directory(sdkPath).absolute;
    if (!sdk.existsSync()) {
      throw StateError(
        'Android SDK not found. Set ANDROID_HOME or configure flutter config --android-sdk.',
      );
    }
    environment['ANDROID_HOME'] = sdk.path;
    environment['ANDROID_SDK_ROOT'] = sdk.path;
    adb = joinPath([sdk.path, 'platform-tools', 'adb$suffix']);
    emulator = joinPath([sdk.path, 'emulator', 'emulator$suffix']);
    if (!File(adb).existsSync() || !File(emulator).existsSync()) {
      throw StateError(
        'Install Android SDK Platform-Tools and Android Emulator in $sdkPath.',
      );
    }
    final gradle = File(project('android/app/build.gradle.kts'))
        .readAsStringSync();
    compileSdk =
        RegExp(
          r'^\s*compileSdk\s*=\s*(\d+)',
          multiLine: true,
        ).firstMatch(gradle)?.group(1) ??
        (throw StateError(
          'Cannot determine compileSdk from android/app/build.gradle.kts.',
        ));
    final hasPlatform = ['android-$compileSdk', 'android-$compileSdk.0'].any(
      (name) => File(
        joinPath([sdk.path, 'platforms', name, 'android.jar']),
      ).existsSync(),
    );
    if (!hasPlatform ||
        !File(joinPath([sdk.path, 'build-tools', buildTools, 'aapt2$suffix']))
            .existsSync()) {
      throw StateError(
        'Install Android SDK Platform $compileSdk and Build-Tools $buildTools using SDK Manager.',
      );
    }
    final extension = File(
      joinPath([
        flutterRoot.path,
        'packages',
        'flutter_tools',
        'gradle',
        'src',
        'main',
        'kotlin',
        'FlutterExtension.kt',
      ]),
    );
    if (extension.existsSync()) {
      final ndk = RegExp(r'ndkVersion:\s*String\s*=\s*"([^"]+)"')
          .firstMatch(extension.readAsStringSync())
          ?.group(1);
      if (ndk != null &&
          !File(joinPath([sdk.path, 'ndk', ndk, 'source.properties']))
              .existsSync()) {
        throw StateError(
          'Install NDK (Side by side) version $ndk using SDK Manager.',
        );
      }
    }

    final javaHome = flutterConfig['jdk-dir'] ?? env['JAVA_HOME'];
    String javaTool(String name) => javaHome == null
        ? '$name$suffix'
        : joinPath([javaHome, 'bin', '$name$suffix']);
    final java = await command(
      javaTool('java'),
      ['-version'],
      logName: 'environment.log',
      capture: true,
    );
    final javac = await command(
      javaTool('javac'),
      ['-version'],
      logName: 'environment.log',
      capture: true,
    );
    final major = int.tryParse(
      RegExp(r'version "(\d+)').firstMatch(java.text)?.group(1) ?? '',
    );
    final compiler = int.tryParse(
      RegExp(r'javac (\d+)').firstMatch(javac.text)?.group(1) ?? '',
    );
    if (!java.ok ||
        !javac.ok ||
        major == null ||
        major < 17 ||
        major != compiler) {
      throw StateError(
        'Install JDK 17 and select it with flutter config --jdk-dir or JAVA_HOME.',
      );
    }
    // Disable Gradle daemon reuse for this run without changing gradle.properties.
    environment['GRADLE_OPTS'] =
        '${env['GRADLE_OPTS'] ?? ''} -Dorg.gradle.daemon=false'.trim();
    if (!File(project('android/app/google-services.json')).existsSync()) {
      throw StateError(
        'The Android build requires the existing google-services.json configuration.',
      );
    }
    for (final tool in [adb, emulator]) {
      final result = await command(tool, [
        tool == adb ? 'version' : '-version',
      ], logName: 'environment.log');
      if (!result.ok) {
        throw StateError('Could not run $tool. Check environment.log.');
      }
    }
    return 0;
  }

  Future<Map<String, String>> emulatorStates() async {
    final result = await command(adb, ['devices'], capture: true);
    if (!result.ok) {
      throw StateError('ADB could not list devices. ${result.text.trim()}');
    }
    return {
      for (final match in RegExp(
        r'^(emulator-\d+)\s+(\S+)',
        multiLine: true,
      ).allMatches(result.text))
        match[1]!: match[2]!,
    };
  }

  Future<String?> nameOf(String id) async {
    final response = await device(id, ['emu', 'avd', 'name']);
    final names = const LineSplitter().convert(response.text.trim());
    return response.ok && names.length >= 2 && names.last == 'OK'
        ? names.first
        : null;
  }

  Future<bool> ready(String id) async {
    final boot = await device(id, ['shell', 'getprop', 'sys.boot_completed']);
    if (!boot.ok || boot.text.trim() != '1') return false;
    final pm = await device(id, ['shell', 'pm', 'path', 'android']);
    if (!pm.ok || !pm.text.contains('package:')) return false;
    final api = await device(id, ['shell', 'getprop', 'ro.build.version.sdk']);
    final level = int.tryParse(api.text.trim());
    if (!api.ok || level == null) return false;
    if (level < minAndroidApi) {
      throw StateError(
        '$id has API $level. Quiz Arena needs API $minAndroidApi or later.',
      );
    }
    androidApi = level;
    return true;
  }

  Future<bool> selectRunning(Duration wait) async {
    final watch = Stopwatch()..start();
    do {
      final states = await emulatorStates();
      final ids = states.keys.toList()..sort();
      if (options.device != null && !states.containsKey(options.device)) {
        throw StateError(
          '${options.device} is not listed by ADB. Start that emulator or use --avd.',
        );
      }
      for (final id in ids) {
        if (interrupted) return false;
        if (states[id] != 'device' ||
            (options.device != null && id != options.device)) {
          continue;
        }
        final name = await nameOf(id);
        if (name == null || (options.avd != null && options.avd != name)) {
          continue;
        }
        try {
          if (!await ready(id)) continue;
        } on StateError catch (error) {
          log('environment.log', error.toString());
          if (options.device != null) rethrow;
          continue;
        }
        serial = id;
        avdName = name;
        return true;
      }
      if (ids.isEmpty || watch.elapsed >= wait) break;
      await Future<void>.delayed(const Duration(seconds: 2));
    } while (!interrupted && watch.elapsed < wait);
    return false;
  }

  Future<void> launch(String name, Duration remaining) async {
    final watch = Stopwatch()..start();
    final before = await emulatorStates();
    final listener = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    ownedExited = false;
    String id;
    try {
      final process = ownedEmulator = await spawn(emulator, [
        '-avd',
        name,
        '-no-window',
        '-no-snapshot',
        '-report-console',
        'tcp:${listener.port},max=10',
      ]);
      unawaited(
        process.exitCode.then((code) {
          if (ownedEmulator == process) ownedExited = true;
          log('emulator.log', 'Emulator process exited with code $code.');
        }),
      );
      for (final stream in [process.stdout, process.stderr]) {
        emulatorStreams.add(
          lines(stream).listen((line) => log('emulator.log', line)),
        );
      }
      final startupTimeout = remaining < const Duration(seconds: 30)
          ? remaining
          : const Duration(seconds: 30);
      final port = await Future.any<int>([
        listener.first.then((socket) async {
          try {
            final response = await ascii.decoder
                .bind(socket)
                .join()
                .timeout(probeTimeout);
            return int.parse(response.trim());
          } finally {
            socket.destroy();
          }
        }),
        process.exitCode.then<int>(
          (code) => throw StateError(
            'AVD $name exited with code $code. Check emulator.log.',
          ),
        ),
      ]).timeout(startupTimeout);
      id = 'emulator-$port';
      if (port < 5554 || port > 5682 || port.isOdd || before.containsKey(id)) {
        throw StateError(
          'The launched AVD reported an unexpected console port.',
        );
      }
    } finally {
      await listener.close();
    }
    log('environment.log', 'Launched $name at $id. Waiting for Android boot.');
    while (!interrupted && !ownedExited && watch.elapsed < remaining) {
      if ((await emulatorStates())[id] == 'device' &&
          await nameOf(id) == name &&
          await ready(id)) {
        avdName = name;
        serial = id;
        launchedEmulator = true;
        return;
      }
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    throw StateError(
      'AVD $name did not finish booting. Check emulator.log and virtualization.',
    );
  }

  Future<void> stopEmulator() async {
    final process = ownedEmulator;
    if (process == null) return;
    final id = serial;
    if (id != null && launchedEmulator && !ownedExited) {
      await device(id, ['emu', 'kill'], logName: 'emulator.log', cleanup: true);
      try {
        await process.exitCode.timeout(probeTimeout);
      } on TimeoutException {
        await stopTree(process);
      }
    } else if (!ownedExited) {
      await stopTree(process);
    }
    for (final subscription in emulatorStreams) {
      await subscription.cancel();
    }
    emulatorStreams.clear();
    ownedEmulator = null;
  }

  Future<int> selectEmulator() async {
    final watch = Stopwatch()..start();
    final initialWait =
        options.device != null || options.bootTimeout.inSeconds < 15
        ? options.bootTimeout
        : const Duration(seconds: 15);
    if (!await selectRunning(initialWait)) {
      if (options.device != null) {
        throw StateError(
          '${options.device} is offline or not ready. Check Android Device Manager.',
        );
      }
      final names = <String>[];
      final listed = await command(
        emulator,
        ['-list-avds'],
        logName: 'environment.log',
        onStdout: (line) {
          if (line.trim().isNotEmpty) names.add(line.trim());
        },
      );
      if (!listed.ok) return listed.code;
      final candidates =
          names
              .where((name) => options.avd == null || name == options.avd)
              .toSet()
              .toList()
            ..sort();
      if (candidates.isEmpty) {
        throw StateError(
          'No matching AVD. Create one in Android Studio Device Manager '
          'with an installed system image at API $minAndroidApi or later.',
        );
      }
      for (final name in candidates) {
        final remaining = options.bootTimeout - watch.elapsed;
        if (interrupted || remaining <= Duration.zero) break;
        try {
          await launch(name, remaining);
          break;
        } on Exception catch (error) {
          log('environment.log', 'Could not start $name. $error');
          await stopEmulator();
        } on StateError catch (error) {
          log('environment.log', 'Could not start $name. $error');
          await stopEmulator();
        }
      }
    }
    if (serial == null) {
      throw StateError(
        'No usable Android emulator. Review environment.log and emulator.log.',
      );
    }
    log(
      'environment.log',
      'Selected $serial, AVD $avdName, API $androidApi. '
          'Started by runner: $launchedEmulator.',
    );
    return 0;
  }

  Future<int> install() async {
    final apk = project('build/app/outputs/flutter-apk/app-debug.apk');
    if (!File(apk).existsSync()) {
      throw StateError('The debug APK was not found at $apk.');
    }
    final result = await device(
      serial!,
      ['install', '-r', apk],
      logName: 'installation.log',
      timeout: const Duration(minutes: 3),
    );
    if (!result.ok ||
        !const LineSplitter().convert(result.text).contains('Success')) {
      return result.ok ? 1 : result.code;
    }
    final verify = await device(serial!, [
      'shell',
      'pm',
      'path',
      appId,
    ], logName: 'installation.log');
    return verify.ok && verify.text.contains('package:') ? 0 : 1;
  }

  Future<void> collectLogcat() async {
    final id = serial;
    if (id == null) {
      log('android_logcat.log', 'No Android emulator was selected.');
      return;
    }
    final output = await device(
      id,
      [
        'logcat',
        '-t',
        '3000',
        '-v',
        'epoch',
        '-s',
        'AndroidRuntime',
        'ActivityTaskManager',
        'ActivityManager',
      ],
      capture: true,
      cleanup: true,
    );
    if (!output.ok) {
      log(
        'android_logcat.log',
        'Logcat collection failed (exit ${output.code}). ${output.text.trim()}',
      );
      return;
    }
    final recent = const LineSplitter().convert(output.text).where((line) {
      final seconds = int.tryParse(line.split('.').first.trim());
      return seconds != null &&
          seconds >= started.millisecondsSinceEpoch ~/ 1000;
    });
    final pidPattern = RegExp(r'^\s*\d+\.\d+\s+(\d+)\s+\d+\s');
    final crashPids = {
      for (final line in recent)
        if (line.contains('Process: $appId, PID:'))
          pidPattern.firstMatch(line)?.group(1),
    }..remove(null);
    final selected = recent.where(
      (line) =>
          line.contains(appId) ||
          (line.contains('AndroidRuntime') &&
              crashPids.contains(pidPattern.firstMatch(line)?.group(1))),
    );
    log(
      'android_logcat.log',
      'Recent Quiz Arena startup and crash messages from $id.',
    );
    log(
      'android_logcat.log',
      selected.isEmpty ? 'No matching messages.' : selected.join('\n'),
    );
  }

  Future<int> run() async {
    if (!File(project('pubspec.yaml')).existsSync()) {
      throw StateError('Run this tool from a complete Quiz Arena checkout.');
    }
    final parent = Directory(project('test_results'))
      ..createSync(recursive: true);
    final timestamp = started
        .toIso8601String()
        .split('.')
        .first
        .replaceAll(':', '-');
    results = parent.createTempSync('${timestamp}_');
    stdout.writeln('Results: ${results.path}');
    log(
      'environment.log',
      'Started ${started.toIso8601String()} on ${Platform.operatingSystem}.',
    );
    final directory = Directory(project('integration_test'));
    if (directory.existsSync()) {
      final prefixLength = root.path.length + 1;
      final files =
          directory
              .listSync(recursive: true, followLinks: false)
              .whereType<File>()
              .where((file) => file.path.endsWith('_test.dart'))
              .map(
                (file) =>
                    file.path.substring(prefixLength).replaceAll('\\', '/'),
              )
              .toList()
            ..sort();
      for (final path in files) {
        final relative = path.substring('integration_test/'.length);
        androidSuites.add(
          SuiteResult(
            path,
            'integration_tests/${relative.substring(0, relative.length - '.dart'.length)}.log',
          ),
        );
      }
    }

    void interrupt(ProcessSignal _) {
      if (interrupted) return;
      interrupted = true;
      final running = activeCommand;
      if (running != null) unawaited(stopTree(running));
      final process = ownedEmulator;
      if (serial == null && process != null) unawaited(stopTree(process));
    }

    signalSubscriptions.add(ProcessSignal.sigint.watch().listen(interrupt));
    if (!Platform.isWindows) {
      signalSubscriptions.add(ProcessSignal.sigterm.watch().listen(interrupt));
    }
    var completed = false;
    try {
      final flutterReady = await stage(
        'Flutter and Dart',
        'environment.log',
        validateFlutter,
      );
      var dependenciesReady = false;
      if (flutterReady) {
        dependenciesReady = await stage(
          'Flutter dependencies',
          'environment.log',
          () async =>
              (await flutter(['pub', 'get'], logName: 'environment.log')).code,
        );
      } else {
        blockedStage(
          'Flutter dependencies',
          'environment.log',
          'Flutter SDK check failed.',
        );
      }

      if (dependenciesReady && !interrupted) {
        await suite(hostSuite, []);
      } else {
        blockSuite(
          hostSuite,
          interrupted ? 'Interrupted.' : 'Flutter dependencies unavailable.',
        );
      }

      var androidReady = false;
      var emulatorReady = false;
      var built = false;
      if (flutterReady) {
        androidReady = await stage(
          'Android prerequisites',
          'environment.log',
          validateAndroid,
        );
      } else {
        blockedStage(
          'Android prerequisites',
          'environment.log',
          'Flutter SDK check failed.',
        );
      }
      if (androidReady && dependenciesReady) {
        built = await stage(
          'Build debug APK',
          'build.log',
          () async => (await flutter([
            'build',
            'apk',
            '--debug',
            '--no-pub',
          ], logName: 'build.log')).code,
        );
      } else {
        blockedStage(
          'Build debug APK',
          'build.log',
          'Android or Flutter prerequisites unavailable.',
        );
      }
      if (androidReady && dependenciesReady) {
        emulatorReady = await stage(
          'Select Android emulator',
          'environment.log',
          selectEmulator,
        );
      } else {
        blockedStage(
          'Select Android emulator',
          'environment.log',
          'Android or Flutter prerequisites unavailable.',
        );
      }
      if (built && emulatorReady) {
        await stage(
          'Install and verify debug APK',
          'installation.log',
          install,
        );
      } else {
        blockedStage(
          'Install and verify debug APK',
          'installation.log',
          'Debug APK or emulator unavailable.',
        );
      }

      for (final result in androidSuites) {
        if (!emulatorReady || interrupted) {
          blockSuite(
            result,
            interrupted ? 'Interrupted.' : 'Android emulator unavailable.',
          );
        } else {
          // Flutter builds and installs a test entry point for each suite.
          await suite(result, ['--no-uninstall', '-d', serial!, result.name]);
        }
      }
      completed = true;
    } finally {
      try {
        await collectLogcat();
      } finally {
        await stopEmulator();
        for (final subscription in signalSubscriptions) {
          await subscription.cancel();
        }
        final success =
            completed &&
            !interrupted &&
            androidSuites.isNotEmpty &&
            stages.values.every((stage) => stage['status'] == 'Passed') &&
            [
              hostSuite,
              ...androidSuites,
            ].every((suite) => suite.status == 'Passed');
        writeSummary(success, completed);
      }
    }
    return interrupted
        ? 130
        : passed
        ? 0
        : 1;
  }

  bool passed = false;

  void writeSummary(bool success, bool completed) {
    passed = success;
    final status = interrupted
        ? 'Interrupted'
        : success
        ? 'Passed'
        : 'Failed';
    final all = [hostSuite, ...androidSuites];
    final groups = <String, List<SuiteResult>>{
      'Unit and widget tests': [hostSuite],
      'Android integration tests': androidSuites,
      'Overall results': all,
    };
    const metrics = ['total', 'passed', 'failed', 'skipped', 'unexecuted'];
    final rows = <List<String>>[
      [
        'Test suite',
        'Total',
        'Passed',
        'Failed',
        'Skipped',
        'Unexecuted cases',
        'Unexecuted suites',
        'Duration (s)',
        'Status',
      ],
    ];

    List<String> row(
      String label,
      List<SuiteResult> suites,
      String rowStatus, {
      int? durationMs,
    }) {
      final counts = suites.map((suite) => suite.report.counts).toList();
      String formatCount(String metric) {
        final known = counts
            .map((count) => count[metric])
            .whereType<int>()
            .toList();
        if (known.isEmpty) return 'N/A';
        final sum = known.fold(0, (a, b) => a + b);
        return known.length == counts.length ? '$sum' : '>=$sum';
      }

      final unexecuted = suites
          .where((suite) => suite.status == 'Unexecuted')
          .length;
      final timed = suites
          .map((suite) => suite.durationMs)
          .whereType<int>()
          .toList();
      final ms =
          durationMs ??
          (timed.isEmpty ? null : timed.fold<int>(0, (a, b) => a + b));
      return [
        label,
        ...metrics.map(formatCount),
        '$unexecuted',
        ms == null ? 'N/A' : (ms / 1000).toStringAsFixed(2),
        rowStatus,
      ];
    }

    String groupStatus(List<SuiteResult> suites) {
      if (suites.isEmpty) return 'Unexecuted (no suites found)';
      final statuses = suites.map((suite) => suite.status).toSet();
      return statuses.join(', ');
    }

    for (final group in groups.entries) {
      final isOverall = group.key == 'Overall results';
      rows.add(
        row(
          group.key,
          group.value,
          isOverall ? status : groupStatus(group.value),
          durationMs: isOverall ? elapsed.elapsedMilliseconds : null,
        ),
      );
    }

    String csvCell(String value) => '"${value.replaceAll('"', '""')}"';
    final detailRows = androidSuites.map(
      (suite) => row(suite.name, [suite], suite.status),
    );
    final csv = [
      ...rows,
      ...detailRows,
    ].map((cells) => cells.map(csvCell).join(',')).join('\r\n');
    logfile('test_summary.csv').writeAsStringSync('$csv\r\n');
    final report = <String, Object?>{
      'startedAt': started.toIso8601String(),
      'finishedAt': DateTime.now().toIso8601String(),
      'status': status,
      'completed': completed,
      'durationMs': elapsed.elapsedMilliseconds,
      'emulator': serial == null
          ? null
          : {
              'id': serial,
              'avd': avdName,
              'api': androidApi,
              'startedByRunner': launchedEmulator,
            },
      'stages': stages,
      'suites': all.map((suite) => suite.toJson()).toList(),
      if (androidSuites.isEmpty)
        'integrationDiscovery':
            'No *_test.dart files found in integration_test/.',
    };
    logfile('test_summary.json').writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(report)}\n',
    );

    String markdownRow(List<String> cells) =>
        '| ${cells.map((cell) => cell.replaceAll('|', r'\|')).join(' | ')} |';
    final board = StringBuffer('# Quiz Arena test scoreboard\n\n')
      ..writeln('Run started ${started.toIso8601String()}.\n')
      ..writeln(markdownRow(rows.first))
      ..writeln(markdownRow(List.filled(rows.first.length, '---')))
      ..writeln(rows.skip(1).map(markdownRow).join('\n'))
      ..writeln(
        '\nN/A indicates unavailable counts. >= shows the known subtotal.',
      )
      ..writeln('\n## Integration suites\n');
    for (final suite in androidSuites) {
      board.writeln('- ${suite.name} — ${suite.status}. ${suite.detail ?? ''}');
    }
    if (androidSuites.isEmpty) {
      board.writeln('No integration test files found.');
    }
    board.writeln('\n## Execution stages\n');
    for (final stage in stages.entries) {
      board.writeln('- ${stage.key} — ${stage.value['status']}.');
    }
    logfile('scoreboard.md').writeAsStringSync(board.toString());
    stdout.writeln('$status. Scoreboard: ${logfile('scoreboard.md').path}');
  }
}
