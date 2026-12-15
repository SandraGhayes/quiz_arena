import 'dart:async';

/// The countdown for one question. It lives in the game provider, not in
/// the widget, so rotating the screen doesn't restart it. The stopwatch
/// measures the exact answer time used for the speed bonus.
class QuestionTimer {
  final int timeLimitSeconds;
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _timer;
  int secondsLeft;

  QuestionTimer(this.timeLimitSeconds) : secondsLeft = timeLimitSeconds;

  /// Starts a new countdown. [onTick] runs every second, [onTimeUp] once
  /// when the time is over.
  void start({
    required void Function() onTick,
    required void Function() onTimeUp,
  }) {
    stop();
    secondsLeft = timeLimitSeconds;
    _stopwatch.reset();
    _stopwatch.start();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      secondsLeft--;
      if (secondsLeft <= 0) {
        stop();
        onTimeUp();
      } else {
        onTick();
      }
    });
  }

  /// Stops the countdown and returns the milliseconds used.
  int stop() {
    _timer?.cancel();
    _timer = null;
    _stopwatch.stop();
    return _stopwatch.elapsedMilliseconds;
  }
}
