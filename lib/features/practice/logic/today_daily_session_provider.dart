import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../data/models/session_result.dart';
import 'daily_question_provider.dart';
import '../../../data/data_providers.dart';

/// Returns the latest session for *today's* daily question (if completed).
final todayDailySessionProvider = FutureProvider<SessionResult?>((ref) async {
  final daily = ref.watch(dailyQuestionProvider);
  final todayIso = DateFormat('yyyy-MM-dd').format(DateTime.now());

  final sessions = await ref.watch(sessionsProvider.future);
  for (final s in sessions) {
    if (s.questionId != daily.question.id) continue;
    final sessionIso = DateFormat('yyyy-MM-dd').format(DateTime.fromMillisecondsSinceEpoch(s.timestampMs));
    if (sessionIso == todayIso) return s;
  }

  return null;
});

