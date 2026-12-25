import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/data_providers.dart';
import '../../../data/models/session_result.dart';

final sessionByIdProvider = FutureProvider.family<SessionResult?, String>((ref, sessionId) async {
  final sessions = await ref.watch(sessionsProvider.future);
  for (final s in sessions) {
    if (s.sessionId == sessionId) return s;
  }
  return null;
});
