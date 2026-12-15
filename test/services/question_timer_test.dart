import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/question_timer.dart';

void main() {
  test('counts down once a second and calls onTimeUp at 0', () {
    fakeAsync((async) {
      QuestionTimer timer = QuestionTimer(3);
      int ticks = 0;
      int timeUps = 0;

      timer.start(onTick: () => ticks++, onTimeUp: () => timeUps++);
      expect(timer.secondsLeft, 3);

      async.elapse(const Duration(seconds: 1));
      expect(timer.secondsLeft, 2);
      expect(ticks, 1);

      async.elapse(const Duration(seconds: 2));
      expect(timer.secondsLeft, 0);
      expect(ticks, 2);
      expect(timeUps, 1);

      // Nothing more happens after the time is up.
      async.elapse(const Duration(seconds: 5));
      expect(ticks, 2);
      expect(timeUps, 1);
    });
  });

  test('stop() cancels the countdown', () {
    fakeAsync((async) {
      QuestionTimer timer = QuestionTimer(5);
      int timeUps = 0;

      timer.start(onTick: () {}, onTimeUp: () => timeUps++);
      async.elapse(const Duration(seconds: 2));
      timer.stop();
      async.elapse(const Duration(seconds: 10));

      expect(timer.secondsLeft, 3);
      expect(timeUps, 0);
    });
  });

  test('start() again resets the seconds for the next question', () {
    fakeAsync((async) {
      QuestionTimer timer = QuestionTimer(20);
      int timeUps = 0;

      timer.start(onTick: () {}, onTimeUp: () => timeUps++);
      async.elapse(const Duration(seconds: 15));
      expect(timer.secondsLeft, 5);

      timer.start(onTick: () {}, onTimeUp: () => timeUps++);
      expect(timer.secondsLeft, 20);
      async.elapse(const Duration(seconds: 10));
      expect(timer.secondsLeft, 10);
      expect(timeUps, 0);
    });
  });

  test('stop() returns the time used in milliseconds', () async {
    QuestionTimer timer = QuestionTimer(20);
    timer.start(onTick: () {}, onTimeUp: () {});
    await Future.delayed(const Duration(milliseconds: 50));
    int used = timer.stop();
    expect(used, greaterThanOrEqualTo(40));
    expect(used, lessThan(20000));
  });
}
