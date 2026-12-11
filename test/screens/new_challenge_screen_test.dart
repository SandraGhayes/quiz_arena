import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quiz_arena/models/trivia_category.dart';
import 'package:quiz_arena/screens/challenges/new_challenge_screen.dart';
import 'package:quiz_arena/services/api/api_exceptions.dart';
import 'package:quiz_arena/services/api_question_source.dart';
import 'package:quiz_arena/services/trivia_api.dart';

/// Category loading that each test finishes by hand.
class _FakeSource extends ApiQuestionSource {
  _FakeSource() : super(TriviaApi(Dio()));

  Completer<List<TriviaCategory>> next = Completer();
  int calls = 0;

  @override
  Future<List<TriviaCategory>> getCategories() {
    calls++;
    return next.future;
  }
}

Future<void> _pump(WidgetTester tester, _FakeSource source) {
  return tester.pumpWidget(
    Provider<ApiQuestionSource>.value(
      value: source,
      child: const MaterialApp(home: NewChallengeScreen()),
    ),
  );
}

void main() {
  testWidgets('shows a spinner, then the Open Trivia categories', (
    tester,
  ) async {
    final source = _FakeSource();
    await _pump(tester, source);

    expect(find.text('Loading categories...'), findsOneWidget);

    source.next.complete(const [
      TriviaCategory(id: 9, name: 'General Knowledge'),
      TriviaCategory(id: 17, name: 'Science & Nature'),
    ]);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Any category'));
    await tester.pumpAndSettle();
    expect(find.text('General Knowledge'), findsWidgets);
    expect(find.text('Science & Nature'), findsWidgets);
  });

  testWidgets('shows the error with Retry, and Retry loads again', (
    tester,
  ) async {
    final source = _FakeSource();
    await _pump(tester, source);

    source.next.completeError(const NoInternetException());
    await tester.pumpAndSettle();

    expect(find.text(const NoInternetException().message), findsOneWidget);

    source.next = Completer();
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(source.calls, 2);

    source.next.complete(const [TriviaCategory(id: 9, name: 'Art')]);
    await tester.pumpAndSettle();
    expect(find.text('Any category'), findsOneWidget);
  });
}
