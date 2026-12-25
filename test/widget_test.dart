import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/question.dart';
import 'package:hirespeak/data/questions/question_bank.dart';
import 'package:hirespeak/features/practice/logic/question_bank_provider.dart';
import 'package:hirespeak/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('first launch shows onboarding with language choice', (tester) async {
    SharedPreferences.setMockInitialValues({});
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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [questionBankProvider.overrideWithValue(bank)],
        child: const HireSpeakApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('HireSpeak'), findsOneWidget);
    expect(find.text('Languages to practise'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Français'), findsOneWidget);
  });
}
