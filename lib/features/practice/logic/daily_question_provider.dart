import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../data/models/question.dart';
import '../../../data/data_providers.dart';
import '../../../data/models/user_settings.dart';
import 'question_bank_provider.dart';

final dailyQuestionProvider = Provider<DailyQuestion>((ref) {
  final bank = ref.watch(questionBankProvider);
  final languages = ref.watch(
    settingsProvider.select((s) => (s.value ?? UserSettings.initial).practiceLanguages),
  );

  final inLanguages = bank.filter(languages: languages);
  final candidates = inLanguages.isNotEmpty ? inLanguages : bank.questions;

  return DailyQuestionResolver(candidates).resolve(DateTime.now());
});

class DailyQuestion {
  const DailyQuestion({required this.dateIso, required this.question});

  final String dateIso; // yyyy-MM-dd
  final Question question;
}

/// Picks one question per calendar day, rotating through [questions] in
/// order so consecutive days never repeat until the list is exhausted.
class DailyQuestionResolver {
  DailyQuestionResolver(this.questions) : assert(questions.isNotEmpty);

  final List<Question> questions;

  DailyQuestion resolve(DateTime now) {
    final day = DateTime.utc(now.year, now.month, now.day);
    final daysSinceEpoch = day.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    return DailyQuestion(
      dateIso: DateFormat('yyyy-MM-dd').format(day),
      question: questions[daysSinceEpoch % questions.length],
    );
  }
}
