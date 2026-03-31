import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/models/question.dart';
import 'question_library_provider.dart';
import '../../progress/logic/progress_provider.dart';

final dailyQuestionProvider = Provider<DailyQuestion>((ref) {
  final library = ref.watch(questionLibraryProvider);
  final progress = ref.watch(progressProvider);

  final roleQuestions = library.questions.where((q) => q.roles.contains(progress.targetRole)).toList();
  final candidates = roleQuestions.isNotEmpty ? roleQuestions : library.questions;

  return DailyQuestionResolver(candidates).resolve();
});

class DailyQuestion {
  const DailyQuestion({required this.dateIso, required this.question});

  final String dateIso; // yyyy-MM-dd
  final Question question;
}

class DailyQuestionResolver {
  DailyQuestionResolver(this.questions);

  final List<Question> questions;

  DailyQuestion resolve() {
    final now = DateTime.now();
    final dateIso = DateFormat('yyyy-MM-dd').format(now);
    final seed = utf8.encode(dateIso).fold<int>(0, (acc, b) => acc + b);
    final idx = seed % questions.length;
    return DailyQuestion(dateIso: dateIso, question: questions[idx]);
  }
}

final dailyQuestionIdOverrideProvider = FutureProvider<String?>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString('dailyQuestionOverrideId');
});

