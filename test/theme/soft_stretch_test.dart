import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/theme/soft_stretch.dart';

Future<void> _pumpList(WidgetTester tester) {
  return tester.pumpWidget(
    MaterialApp(
      scrollBehavior: const SoftStretchScrollBehavior(),
      home: ListView(
        children: [for (var i = 0; i < 3; i++) const SizedBox(height: 100)],
      ),
    ),
  );
}

double _stretch(WidgetTester tester) =>
    tester.widget<StretchEffect>(find.byType(StretchEffect)).stretchStrength;

void main() {
  testWidgets('many quick pulls never stretch past the limit', (tester) async {
    await _pumpList(tester);

    for (var i = 0; i < 30; i++) {
      final gesture = await tester.startGesture(const Offset(400, 300));
      await gesture.moveBy(const Offset(0, -60));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveBy(const Offset(0, -60));
      await tester.pump(const Duration(milliseconds: 16));
      // Pulling up past the bottom stretches towards the top.
      expect(_stretch(tester), lessThan(0));
      expect(
        _stretch(tester).abs(),
        lessThanOrEqualTo(SoftStretchIndicator.maxStretch),
      );
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 16));
    }

    await tester.pumpAndSettle();
    expect(_stretch(tester), 0);
  });

  testWidgets('pulling down from the top stretches downwards', (tester) async {
    await _pumpList(tester);

    final gesture = await tester.startGesture(const Offset(400, 100));
    await gesture.moveBy(const Offset(0, 60));
    await gesture.moveBy(const Offset(0, 200));
    await tester.pump();

    expect(_stretch(tester), greaterThan(0));
    expect(
      _stretch(tester),
      lessThanOrEqualTo(SoftStretchIndicator.maxStretch),
    );

    await gesture.up();
    await tester.pumpAndSettle();
    expect(_stretch(tester), 0);
  });
}
