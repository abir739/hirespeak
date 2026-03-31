import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/session_result.dart';
import '../../progress/logic/progress_provider.dart';

final sessionsProvider = FutureProvider<List<SessionResult>>((ref) async {
  final repo = ref.read(localStorageRepositoryProvider);
  return repo.loadSessions();
});

final sessionByIdProvider = FutureProvider.family<SessionResult?, String>((ref, sessionId) async {
  final sessions = await ref.watch(sessionsProvider.future);
  for (final s in sessions) {
    if (s.sessionId == sessionId) return s;
  }
  return null;
});

