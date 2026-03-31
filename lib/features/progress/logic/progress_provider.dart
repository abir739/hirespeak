import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:riverpod/legacy.dart';

import '../../../data/models/session_result.dart';
import '../../../data/models/user_progress.dart';
import '../../../data/repositories/local_storage_repository.dart';
import '../../practice/logic/question_library_provider.dart';

final localStorageRepositoryProvider = Provider<LocalStorageRepository>((ref) {
  return LocalStorageRepository();
});

final progressProvider = StateNotifierProvider<ProgressNotifier, UserProgress>((ref) {
  return ProgressNotifier(ref);
});

class ProgressNotifier extends StateNotifier<UserProgress> {
  ProgressNotifier(this.ref) : super(UserProgress.initial()) {
    _load();
  }

  final Ref ref;

  Future<void> _load() async {
    final repo = ref.read(localStorageRepositoryProvider);
    final loaded = await repo.loadProgress();
    state = loaded;
  }

  Future<void> _persist() async {
    final repo = ref.read(localStorageRepositoryProvider);
    await repo.saveProgress(state);
  }

  Future<void> setTargetRole(String role) async {
    state = state.copyWith(targetRole: role);
    await _persist();
  }

  Future<void> setReminderTimeMinutes(int? minutes) async {
    state = state.copyWith(reminderTimeMinutes: minutes);
    await _persist();
  }

  Future<void> resetAll() async {
    await ref.read(localStorageRepositoryProvider).resetAll();
    state = UserProgress.initial();
  }

  Future<void> recordSession(SessionResult result) async {
    await ref.read(localStorageRepositoryProvider).addSession(result);

    final todayIso = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final prevIso = state.lastActiveDateIso;

    var streak = state.streak;
    if (prevIso == null) {
      streak = 1;
    } else if (prevIso == todayIso) {
      // keep streak
    } else {
      final prevDate = DateTime.parse(prevIso);
      final today = DateTime.parse(todayIso);
      final diffDays = today.difference(prevDate).inDays;
      streak = diffDays == 1 ? (streak + 1) : 1;
    }

    final completed = {...state.completedQuestionIds, result.questionId}.toList();
    final xpGain = (10 + (result.score ~/ 10)).clamp(10, 25);
    final xp = state.xp + xpGain;

    final library = ref.read(questionLibraryProvider);
    final q = library.byId(result.questionId);
    final weakAreas = Map<String, int>.from(state.weakAreas);
    if (result.score < 60) {
      weakAreas.update(q.type.name, (v) => v + 1, ifAbsent: () => 1);
    }

    state = state.copyWith(
      streak: streak,
      xp: xp,
      lastActiveDateIso: todayIso,
      completedQuestionIds: completed,
      weakAreas: weakAreas,
    );
    await _persist();
  }
}

