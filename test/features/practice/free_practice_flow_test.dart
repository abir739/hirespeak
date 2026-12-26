import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/core/router/app_router.dart';
import 'package:hirespeak/core/speech/speech_providers.dart';
import 'package:hirespeak/data/data_providers.dart';
import 'package:hirespeak/data/local/app_database.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/question.dart';
import 'package:hirespeak/data/models/user_settings.dart';
import 'package:hirespeak/data/questions/question_bank.dart';
import 'package:hirespeak/features/practice/logic/question_bank_provider.dart';
import 'package:hirespeak/main.dart';

import '../../helpers/speech_fakes.dart';
import '../../helpers/test_data.dart';

final twoQuestions = QuestionBank([
  for (final text in ['Tell me about yourself.', 'Why this company?'])
    Question(
      id: 'en_hr_${text.length}',
      language: PracticeLanguage.en,
      category: QuestionCategory.hr,
      text: text,
      modelAnswer: 'I build mobile apps.',
      keywords: const ['mobile'],
    ),
]);

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = memoryDatabase();
    container = ProviderContainer(
      overrides: [
        builtInQuestionBankProvider.overrideWithValue(twoQuestions),
        appDatabaseProvider.overrideWithValue(db),
        speechEngineProvider.overrideWithValue(FakeEngine(FakeModel())),
        answerRecorderFactoryProvider.overrideWithValue(FakeRecorder.new),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pump();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  /// Types an answer on the session screen and opens its feedback.
  Future<String> answer(WidgetTester tester) async {
    final question = twoQuestions.questions.firstWhere((q) => find.text(q.text).evaluate().isNotEmpty);
    await tapText(tester, 'Type instead');
    await tester.enterText(find.byType(TextField), 'I build mobile apps.');
    await tester.pump();
    await tapText(tester, 'Get feedback');
    return question.text;
  }

  testWidgets('practise one question after another, then finish', (tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);
    await tester.runAsync(
      () => db.writeSettings(TimestampedSettings(UserSettings.initial.copyWith(onboardingCompleted: true), 1)),
    );
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const HireSpeakApp()));
    await tester.pumpAndSettle();

    await tapText(tester, 'Start practising');
    expect(find.text('2 questions match.'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('Start'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    final first = await answer(tester);
    expect(find.text('Content score'), findsOneWidget);
    expect(find.text('1 question answered in this practice.'), findsOneWidget);

    await tester.ensureVisible(find.text('Next question'));
    await tester.runAsync(() async {
      await tester.tap(find.text('Next question'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    final second = await answer(tester);
    expect(second, isNot(first));
    expect(find.text('2 questions answered in this practice.'), findsOneWidget);

    await tapText(tester, 'Finish');
    expect(container.read(routerProvider).routeInformationProvider.value.uri.path, '/home');
    expect((await tester.runAsync(db.allSessions))!, hasLength(2));
  });
}
