import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/firebase/auth_providers.dart';
import '../../../data/models/session_result.dart';
import '../../progress/logic/progress_provider.dart';

final sessionsProvider = FutureProvider<List<SessionResult>>((ref) async {
  final firebaseReady = ref.watch(firebaseReadyProvider);
  final uid = ref
      .watch(authUserStreamProvider)
      .maybeWhen(data: (u) => u?.uid, orElse: () => null);

  if (firebaseReady && uid != null) {
    return ref.read(firebaseProgressRepositoryProvider).loadSessions(userId: uid);
  }
  return ref.read(localStorageRepositoryProvider).loadSessions();
});

final sessionByIdProvider = FutureProvider.family<SessionResult?, String>((ref, sessionId) async {
  final sessions = await ref.watch(sessionsProvider.future);
  for (final s in sessions) {
    if (s.sessionId == sessionId) return s;
  }
  return null;
});

