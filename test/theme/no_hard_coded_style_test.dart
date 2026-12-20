import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The project rule for the look of the app (Requirement #1): colours, text
/// styles and spacing come from the theme, never from numbers written inside
/// a screen. This test reads the source of every screen and fails, with the
/// file and line, when one breaks the rule.
///
/// To fix a failure, use the theme: `Theme.of(context).colorScheme`,
/// `Theme.of(context).textTheme`, and `context.spacing` (see
/// lib/theme/app_spacing.dart).
void main() {
  /// Things a screen may not write.
  final rules = <String, RegExp>{
    'a fixed colour (use Theme.of(context).colorScheme)': RegExp(
      r'\bColors\.|\bColor\(0x|\bColor\.from',
    ),
    'a text style written by hand (use Theme.of(context).textTheme)': RegExp(
      r'\bTextStyle\(|\bfontSize:|\bfontWeight:|\bfontFamily:',
    ),
    'a fixed gap (use context.spacing)': RegExp(
      r'EdgeInsets\.(all|symmetric|only|fromLTRB)\([^)]*(?<![\w.])[1-9]\d*\b|'
      r'SizedBox\(\s*(height|width):\s*[1-9][\d.]*,?\s*\)|'
      r'\b(maxWidth|maxHeight):\s*[1-9]|'
      r'(BorderRadius|Radius)\.circular\(\s*[1-9]',
    ),
  };

  /// A plain multiple of a spacing step ("context.spacing.xxl * 3") is a
  /// number too, but it is built from the theme, so it is allowed.
  final fromTheme = RegExp(r'context\.spacing\.\w+\s*\*\s*[\d.]+');

  List<File> dartFiles(String folder) {
    return Directory(folder)
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
  }

  List<String> problems(String folder) {
    final found = <String>[];
    for (final file in dartFiles(folder)) {
      // Comments are blanked (not removed) so line numbers stay right.
      final text = file
          .readAsLinesSync()
          .map((line) => line.trim().startsWith('//') ? '' : line)
          .join('\n')
          .replaceAllMapped(
            fromTheme,
            (m) => 'context.spacing.x'.padRight(m[0]!.length),
          );
      rules.forEach((description, pattern) {
        for (final match in pattern.allMatches(text)) {
          final line = '\n'.allMatches(text.substring(0, match.start)).length;
          found.add(
            '${file.path}:${line + 1}: $description\n    ${match[0]!.trim()}',
          );
        }
      });
    }
    return found;
  }

  test('the screens use only theme colours, text styles and spacing', () {
    final found = problems('lib/screens');

    expect(found, isEmpty, reason: found.join('\n'));
  });

  test('the view-models do not build any UI style', () {
    final found = problems('lib/providers');

    expect(found, isEmpty, reason: found.join('\n'));
  });

  group('the checker itself', () {
    bool flags(String code) {
      final checked = code.replaceAll(fromTheme, 'context.spacing.x');
      return rules.values.any((pattern) => pattern.hasMatch(checked));
    }

    test('catches fixed gaps and styles', () {
      expect(flags('const SizedBox(height: 8)'), isTrue);
      expect(flags('EdgeInsets.all(16)'), isTrue);
      expect(flags('EdgeInsets.symmetric(vertical: 4)'), isTrue);
      expect(flags('EdgeInsets.fromLTRB(16, 0, 16, 96)'), isTrue);
      expect(flags('BoxConstraints(maxWidth: 600)'), isTrue);
      expect(flags('TextStyle(color: c)'), isTrue);
      expect(flags('copyWith(fontWeight: FontWeight.bold)'), isTrue);
      expect(flags('color: Colors.red'), isTrue);
      expect(flags('Color(0xFF112233)'), isTrue);
      expect(flags('BorderRadius.circular(8)'), isTrue);
    });

    test('catches a gap written on the next line', () {
      expect(flags('SizedBox(\n  height: 18,\n)'), isTrue);
    });

    test('allows the fixed size of a spinner, which is not a gap', () {
      expect(
        flags('SizedBox(\n  width: 18,\n  height: 18,\n  child: Spinner(),\n)'),
        isFalse,
      );
    });

    test('allows what comes from the theme', () {
      expect(flags('SizedBox(height: context.spacing.sm)'), isFalse);
      expect(flags('EdgeInsets.all(context.spacing.lg)'), isFalse);
      expect(
        flags('EdgeInsets.symmetric(vertical: context.spacing.xs)'),
        isFalse,
      );
      expect(
        flags('EdgeInsets.fromLTRB(context.spacing.lg, 0, 0, 0)'),
        isFalse,
      );
      expect(
        flags('EdgeInsets.only(bottom: context.spacing.xxl * 3)'),
        isFalse,
      );
      expect(flags('color: Theme.of(context).colorScheme.primary'), isFalse);
      expect(flags('const SizedBox.shrink()'), isFalse);
      expect(flags('EdgeInsets.zero'), isFalse);
    });
  });
}
