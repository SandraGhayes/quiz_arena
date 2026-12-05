import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/database_lifecycle.dart';

void main() {
  late int closeCalls;
  late DatabaseLifecycle lifecycle;

  setUp(() {
    closeCalls = 0;
    lifecycle = DatabaseLifecycle(() async {
      closeCalls++;
    });
  });

  for (AppLifecycleState state in [
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.detached,
  ]) {
    test('closes the database when the app is ${state.name}', () async {
      await lifecycle.handleState(state);

      expect(closeCalls, 1);
    });
  }

  for (AppLifecycleState state in [
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    test('keeps the database open when the app is ${state.name}', () async {
      await lifecycle.handleState(state);

      expect(closeCalls, 0);
    });
  }
}
