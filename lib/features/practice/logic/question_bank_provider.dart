import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/data_providers.dart';
import '../../../data/models/question.dart';
import '../../../data/questions/personal_questions.dart';
import '../../../data/questions/question_bank.dart';

/// Questions bundled with the app, loaded once at startup in `main()` and
/// injected with `builtInQuestionBankProvider.overrideWithValue(...)`.
final builtInQuestionBankProvider = Provider<QuestionBank>((ref) {
  throw StateError('builtInQuestionBankProvider must be overridden at startup');
});

/// Questions the user imported, stored in the local database.
final userQuestionsProvider = StreamProvider<List<Question>>((ref) {
  return ref.watch(appDatabaseProvider).watchUserQuestions();
});

/// Every question the app can show: built-in plus the user's own.
final questionBankProvider = Provider<QuestionBank>((ref) {
  final builtIn = ref.watch(builtInQuestionBankProvider);
  final personal = ref.watch(userQuestionsProvider).value ?? const <Question>[];
  return PersonalQuestions.merge(builtIn, personal);
});
