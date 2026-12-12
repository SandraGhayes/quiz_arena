import 'dart:async';

class QuestionTimer {
  final int timeLimitSeconds;
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _timer;
  int secondsLeft;

  QuestionTimer(this.timeLimitSeconds) : secondsLeft = timeLimitSeconds;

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

  int stop() {
    _timer?.cancel();
    _timer = null;
    _stopwatch.stop();
    return _stopwatch.elapsedMilliseconds;
  }
}
