import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/data_providers.dart';
import '../../practice/logic/question_bank_provider.dart';
import 'progress_stats.dart';

/// Streak, XP and weak areas, recomputed whenever the sessions change.
final progressProvider = Provider<ProgressStats>((ref) {
  final sessions = ref.watch(sessionsProvider).value;
  if (sessions == null) return ProgressStats.empty;
  return ProgressStats.fromSessions(
    sessions,
    bank: ref.watch(questionBankProvider),
    now: DateTime.now(),
  );
});
