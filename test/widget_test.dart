import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/data_providers.dart';
import 'package:hirespeak/data/local/app_database.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/question.dart';
import 'package:hirespeak/data/questions/question_bank.dart';
import 'package:hirespeak/features/practice/logic/question_bank_provider.dart';
import 'package:hirespeak/main.dart';

import 'helpers/test_data.dart';

final bank = QuestionBank([
  const Question(
    id: 'en_hr_test',
    language: PracticeLanguage.en,
    category: QuestionCategory.hr,
    text: 'Tell me about yourself.',
    modelAnswer: 'I build mobile apps.',
    keywords: ['mobile'],
  ),
]);

void main() {
  late AppDatabase db;

  setUp(() => db = memoryDatabase());
  tearDown(() => db.close());

  Widget app() => ProviderScope(
        overrides: [
          builtInQuestionBankProvider.overrideWithValue(bank),
          appDatabaseProvider.overrideWithValue(db),
        ],
        child: const HireSpeakApp(),
      );

  testWidgets('first launch shows onboarding with language choice', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.text('HireSpeak'), findsOneWidget);
    expect(find.text('Languages to practise'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Français'), findsOneWidget);
  });

  testWidgets('finishing onboarding saves settings and opens home', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    final saved = (await tester.runAsync(db.readSettings))!.settings;
    expect(saved.onboardingCompleted, isTrue);
    expect(saved.practiceLanguages, {PracticeLanguage.fr});
    expect(find.text('Languages to practise'), findsNothing);
    // Home shows the daily question; with no French question in this bank
    // it falls back to the English one instead of showing nothing.
    await tester.scrollUntilVisible(find.text('Tell me about yourself.'), 200);
    expect(find.text('Tell me about yourself.'), findsOneWidget);
  });
}
