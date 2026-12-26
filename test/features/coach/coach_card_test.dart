import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/data_providers.dart';
import 'package:hirespeak/data/local/app_database.dart';
import 'package:hirespeak/features/coach/logic/answer_coach.dart';
import 'package:hirespeak/features/coach/logic/coach_prompt.dart';
import 'package:hirespeak/features/coach/logic/coach_providers.dart';
import 'package:hirespeak/features/coach/logic/coach_review.dart';
import 'package:hirespeak/features/coach/ui/coach_card.dart';

import '../../helpers/test_data.dart';
import 'coach_samples.dart';

class FakeCoach implements AnswerCoach {
  final requests = <CoachRequest>[];
  Completer<CoachResult>? pending;
  CoachException? error;

  @override
  Future<CoachResult> review(CoachRequest request) {
    requests.add(request);
    if (error case final e?) return Future.error(e);
    pending = Completer<CoachResult>();
    return pending!.future;
  }

  void answer() => pending!.complete(
        CoachResult(CoachReview.fromModel(sampleReviewJson(), transcript: sampleTranscript), model: 'lite'),
      );
}

void main() {
  late AppDatabase db;
  late FakeCoach coach;
  final answered = session('s1', questionId: behaviouralQuestion.id);

  setUp(() {
    db = memoryDatabase();
    coach = FakeCoach();
  });
  tearDown(() => db.close());

  Future<void> show(WidgetTester tester, {AnswerCoach? withCoach}) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          answerCoachProvider.overrideWithValue(withCoach),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: CoachCard(session: answered, question: behaviouralQuestion)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Taps, then lets the database and the fake coach answer. Plain pumps, not
  /// pumpAndSettle: the spinner turns for as long as a review is pending.
  Future<void> tapAndWait(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('without Firebase, the card says AI feedback is not available', (tester) async {
    await show(tester);
    expect(find.text('AI feedback is not available in this build yet.'), findsOneWidget);
    expect(find.text('Get AI feedback'), findsNothing);
  });

  testWidgets('asks for consent once, then shows the review', (tester) async {
    await show(tester, withCoach: coach);

    await tapAndWait(tester, 'Get AI feedback');
    expect(find.text('Send your answer to the AI?'), findsOneWidget);
    await tapAndWait(tester, 'Send');

    expect(coach.requests.single.transcript, answered.transcript);
    expect(find.text('Reviewing your answer...'), findsOneWidget);

    coach.answer();
    await tester.pumpAndSettle();

    expect(find.text('A clear answer with a concrete result.'), findsOneWidget);
    expect(find.text('Task: weak'), findsOneWidget);
    expect(find.text('Result: missing'), findsOneWidget);
    expect(find.text('I have worked with Flutter for three years'), findsOneWidget);
    expect(find.textContaining('[number] users'), findsOneWidget);
    expect(await tester.runAsync(() => db.watchAiConsent().first), isTrue);
    expect(await tester.runAsync(() => db.watchCoachReview('s1').first), isNotNull);
  });

  testWidgets('cancelling consent sends nothing', (tester) async {
    await show(tester, withCoach: coach);

    await tapAndWait(tester, 'Get AI feedback');
    await tapAndWait(tester, 'Cancel');

    expect(coach.requests, isEmpty);
    expect(await tester.runAsync(() => db.watchAiConsent().first), isFalse);
  });

  testWidgets('after consent, a failure shows its reason and a retry', (tester) async {
    await tester.runAsync(() => db.writeAiConsent(true, nowMs: 1));
    coach.error = const CoachQuotaExceeded();
    await show(tester, withCoach: coach);

    await tapAndWait(tester, 'Get AI feedback');

    expect(find.text('Send your answer to the AI?'), findsNothing);
    expect(find.textContaining('free AI limit for today is used up'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });
}
