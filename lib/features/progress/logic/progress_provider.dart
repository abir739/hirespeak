import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:riverpod/legacy.dart';

import '../../../core/services/firebase/auth_providers.dart';
import '../../../core/services/firebase/firestore_instance.dart';
import '../../../data/models/practice_language.dart';
import '../../../data/models/session_result.dart';
import '../../../data/models/user_progress.dart';
import '../../../data/repositories/firebase_progress_repository.dart';
import '../../../data/repositories/local_storage_repository.dart';
import '../../practice/logic/question_bank_provider.dart';

final localStorageRepositoryProvider = Provider<LocalStorageRepository>((ref) {
  return LocalStorageRepository();
});

final firebaseProgressRepositoryProvider = Provider<FirebaseProgressRepository>((ref) {
  return FirebaseProgressRepository(firestore: ref.read(firestoreInstanceProvider));
});

final progressProvider = StateNotifierProvider<ProgressNotifier, UserProgress>((ref) {
  return ProgressNotifier(ref);
});

class ProgressNotifier extends StateNotifier<UserProgress> {
  ProgressNotifier(this.ref) : super(UserProgress.initial()) {
    ref.listen<AsyncValue<User?>>(authUserStreamProvider, (previous, next) {
      _load();
    });
    _load();
  }

  final Ref ref;

  bool get _firebaseReady => ref.read(firebaseReadyProvider);

  String? get _currentUid => ref
      .read(authUserStreamProvider)
      .maybeWhen(data: (u) => u?.uid, orElse: () => null);

  Future<void> _load() async {
    UserProgress loaded;
    final uid = _currentUid;
    if (_firebaseReady && uid != null) {
      loaded = await ref.read(firebaseProgressRepositoryProvider).loadProgress(userId: uid);
    } else {
      loaded = await ref.read(localStorageRepositoryProvider).loadProgress();
    }
    state = loaded;
  }

  Future<void> _persist() async {
    final uid = _currentUid;
    if (_firebaseReady && uid != null) {
      await ref.read(firebaseProgressRepositoryProvider).saveProgress(
            userId: uid,
            progress: state,
          );
      return;
    }
    await ref.read(localStorageRepositoryProvider).saveProgress(state);
  }

  Future<void> setPracticeLanguages(Set<PracticeLanguage> languages) async {
    if (languages.isEmpty) return;
    state = state.copyWith(practiceLanguages: languages);
    await _persist();
  }

  Future<void> setReminderTimeMinutes(int? minutes) async {
    state = state.copyWith(reminderTimeMinutes: minutes);
    await _persist();
  }

  Future<void> resetAll() async {
    final uid = _currentUid;
    if (_firebaseReady && uid != null) {
      await ref.read(firebaseProgressRepositoryProvider).resetAll(userId: uid);
    } else {
      await ref.read(localStorageRepositoryProvider).resetAll();
    }
    state = UserProgress.initial();
  }

  Future<void> recordSession(SessionResult result) async {
    final uid = _currentUid;
    if (_firebaseReady && uid != null) {
      await ref.read(firebaseProgressRepositoryProvider).addSession(userId: uid, session: result);
    } else {
      await ref.read(localStorageRepositoryProvider).addSession(result);
    }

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

    final q = ref.read(questionBankProvider).byId(result.questionId);
    final weakAreas = Map<String, int>.from(state.weakAreas);
    if (q != null && result.score < 60) {
      weakAreas.update(q.category.name, (v) => v + 1, ifAbsent: () => 1);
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

