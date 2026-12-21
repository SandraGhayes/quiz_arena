import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/theme/app_spacing.dart';
import 'package:quiz_arena/theme/app_theme.dart';
import 'package:quiz_arena/theme/breakpoints.dart';

void main() {
  group('AppTheme', () {
    test('light and dark are Material 3 themes of the right brightness', () {
      expect(AppTheme.light.useMaterial3, isTrue);
      expect(AppTheme.dark.useMaterial3, isTrue);
      expect(AppTheme.light.brightness, Brightness.light);
      expect(AppTheme.dark.brightness, Brightness.dark);
    });

    test('both themes come from the same seed but have different colours', () {
      final light = AppTheme.light.colorScheme;
      final dark = AppTheme.dark.colorScheme;

      expect(light.primary, isNot(dark.primary));
      expect(light.surface, isNot(dark.surface));
      expect(light.brightness, Brightness.light);
      expect(dark.brightness, Brightness.dark);
    });

    test('headings are bold so screens do not set a weight', () {
      final text = AppTheme.light.textTheme;

      expect(text.headlineSmall?.fontWeight, FontWeight.bold);
      expect(text.titleLarge?.fontWeight, FontWeight.bold);
      expect(text.bodyMedium?.fontWeight, isNot(FontWeight.bold));
    });

    test('both themes carry the spacing extension', () {
      expect(AppTheme.light.extension<AppSpacing>(), isNotNull);
      expect(AppTheme.dark.extension<AppSpacing>(), isNotNull);
    });

    testWidgets('a screen gets the spacing from the theme it sits in', (
      tester,
    ) async {
      late AppSpacing found;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light.copyWith(
            extensions: const [AppSpacing(lg: 20)],
          ),
          home: Builder(
            builder: (context) {
              found = context.spacing;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(found.lg, 20);
    });

    testWidgets('a bare MaterialApp falls back to the standard spacing', (
      tester,
    ) async {
      late AppSpacing found;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              found = context.spacing;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(found.lg, AppSpacing.standard.lg);
    });
  });

  group('AppSpacing', () {
    test('lerp moves between two spacings', () {
      const a = AppSpacing(lg: 10);
      const b = AppSpacing(lg: 20);

      expect(a.lerp(b, 0.5).lg, 15);
      expect(a.lerp(null, 0.5).lg, 10);
    });

    test('copyWith keeps what is not changed', () {
      final changed = AppSpacing.standard.copyWith(md: 99);

      expect(changed.md, 99);
      expect(changed.lg, AppSpacing.standard.lg);
    });

    test('the sizes grow from xs to xxl', () {
      const s = AppSpacing.standard;

      expect(s.xs < s.sm && s.sm < s.md && s.md < s.lg, isTrue);
      expect(s.lg < s.xl && s.xl < s.xxl, isTrue);
    });
  });

  group('Breakpoints', () {
    test('a narrow portrait phone is not wide', () {
      expect(
        Breakpoints.isWideSize(const Size(400, 800), Orientation.portrait),
        isFalse,
      );
    });

    test('a tablet in portrait is wide', () {
      expect(
        Breakpoints.isWideSize(const Size(800, 1200), Orientation.portrait),
        isTrue,
      );
    });

    test('a phone in landscape is wide', () {
      expect(
        Breakpoints.isWideSize(const Size(800, 400), Orientation.landscape),
        isTrue,
      );
    });

    test('exactly 600 wide counts as wide', () {
      expect(
        Breakpoints.isWideSize(const Size(600, 900), Orientation.portrait),
        isTrue,
      );
      expect(
        Breakpoints.isWideSize(const Size(599, 900), Orientation.portrait),
        isFalse,
      );
    });
  });
}
