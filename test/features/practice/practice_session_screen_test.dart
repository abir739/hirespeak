import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/core/router/app_router.dart';
import 'package:hirespeak/core/speech/speech_providers.dart';
import 'package:hirespeak/data/data_providers.dart';
import 'package:hirespeak/data/local/app_database.dart';
import 'package:hirespeak/data/models/user_settings.dart';
import 'package:hirespeak/features/practice/logic/question_bank_provider.dart';
import 'package:hirespeak/main.dart';

import '../../helpers/speech_fakes.dart';
import '../../helpers/test_data.dart';

void main() {
  late AppDatabase db;
  late FakeRecorder recorder;
  late FakeEngine engine;
  late ProviderContainer container;

  setUp(() {
    db = memoryDatabase();
    recorder = FakeRecorder();
    engine = FakeEngine(FakeModel());
    container = ProviderContainer(
      overrides: [
        builtInQuestionBankProvider.overrideWithValue(bank),
        appDatabaseProvider.overrideWithValue(db),
        speechEngineProvider.overrideWithValue(engine),
        answerRecorderFactoryProvider.overrideWithValue(() => recorder),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  /// Scrolls to a button below the small test screen, then taps it.
  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pump();
    await tester.tap(find.text(text));
  }

  Future<void> openSession(WidgetTester tester) async {
    // A tall phone-like screen, so feedback cards are all laid out.
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);
    await tester.runAsync(
      () => db.writeSettings(TimestampedSettings(UserSettings.initial.copyWith(onboardingCompleted: true), 1)),
    );
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const HireSpeakApp()));
    await tester.pumpAndSettle();
    container.read(routerProvider).push('/practice/session/$questionId');
    await tester.pumpAndSettle();
  }

  testWidgets('record, correct the transcript and get feedback', (tester) async {
    await openSession(tester);
    expect(find.text('Tell me about yourself.'), findsOneWidget);

    await tapText(tester, 'Record your answer');
    await tester.pump();
    expect(find.text('Stop'), findsOneWidget);
    expect(find.text('Keep going'), findsOneWidget);

    await tapText(tester, 'Stop');
    await tester.pumpAndSettle();
    expect(find.text('Your answer'), findsOneWidget);
    expect(find.text(engine.transcript), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'I build mobile apps with Flutter.');
    await tester.pump();
    await tapText(tester, 'Get feedback');
    await tester.pumpAndSettle();

    expect(find.text('Content score'), findsOneWidget);
    expect(find.text('I build mobile apps with Flutter.'), findsOneWidget);
    expect(find.text('Delivery'), findsOneWidget);
    expect(find.text('1:00'), findsOneWidget);

    final saved = (await tester.runAsync(db.allSessions))!.single;
    expect(saved.transcript, 'I build mobile apps with Flutter.');
    expect(saved.metrics, isNotNull);
  });

  testWidgets('without the model, recording is disabled and the download is offered', (tester) async {
    engine.model.downloaded = false;
    await openSession(tester);

    final record = tester.widget<FilledButton>(
      find.ancestor(of: find.text('Record your answer'), matching: find.byWidgetPredicate((w) => w is FilledButton)),
    );
    expect(record.onPressed, isNull);
    expect(find.text('Download (0 MB)'), findsOneWidget);

    await tapText(tester, 'Download (0 MB)');
    await tester.pumpAndSettle();

    final enabled = tester.widget<FilledButton>(
      find.ancestor(of: find.text('Record your answer'), matching: find.byWidgetPredicate((w) => w is FilledButton)),
    );
    expect(enabled.onPressed, isNotNull);
  });

  testWidgets('typing instead goes straight to the answer field', (tester) async {
    await openSession(tester);

    await tapText(tester, 'Type instead');
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);
  });
}
