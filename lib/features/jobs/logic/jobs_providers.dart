import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/firebase/auth_providers.dart';
import '../../../core/services/firebase/firebase_init.dart';
import '../../../data/data_providers.dart';
import '../../../data/models/job.dart';
import '../../../data/models/practice_language.dart';
import '../../coach/logic/answer_coach.dart';
import 'job_maker.dart';
import 'job_prompt.dart';

/// The question maker, or null when this build can't call the AI (same
/// conditions as the coach).
final jobMakerProvider = Provider<JobMaker?>((ref) {
  if (!ref.watch(firebaseReadyProvider) || !FirebaseInit.appCheckActive) return null;
  return geminiJobMaker();
});

/// Saved job offers, newest first.
final jobsProvider = StreamProvider<List<Job>>((ref) {
  return ref.watch(appDatabaseProvider).watchJobs();
});

/// What the user wrote about their background, kept on this device.
final aiBackgroundProvider = StreamProvider<String>((ref) {
  return ref.watch(appDatabaseProvider).watchAiBackground();
});

class NewJobState {
  const NewJobState({this.loading = false, this.error});

  final bool loading;
  final String? error;
}

/// Making questions for a new job offer.
final newJobProvider = NotifierProvider.autoDispose<NewJobController, NewJobState>(NewJobController.new);

class NewJobController extends Notifier<NewJobState> {
  NewJobController({Random? random, DateTime Function()? clock})
      : _random = random ?? Random(),
        _clock = clock ?? DateTime.now;

  final Random _random;
  final DateTime Function() _clock;

  /// Offers shorter than this are too vague to make specific questions.
  static const minDescriptionChars = 200;

  @override
  NewJobState build() => const NewJobState();

  /// Makes and saves the questions; returns the new job's id, or null with
  /// [NewJobState.error] set.
  Future<String?> create({
    required String description,
    required PracticeLanguage language,
    String background = '',
  }) async {
    if (state.loading) return null;
    final maker = ref.read(jobMakerProvider);
    if (maker == null) {
      state = const NewJobState(error: 'Making questions needs the AI, which is not set up in this build.');
      return null;
    }
    if (description.trim().length < minDescriptionChars) {
      state = const NewJobState(error: 'Paste the whole job description: it is too short to make specific questions.');
      return null;
    }

    state = const NewJobState(loading: true);
    final db = ref.read(appDatabaseProvider);
    final now = _clock().millisecondsSinceEpoch;
    try {
      await db.writeAiBackground(background.trim(), nowMs: now);
      final (set, _) = await maker.make(
        JobRequest(
          description: description,
          language: language,
          background: background,
        ),
      );
      final jobId = '${now.toRadixString(36)}${_random.nextInt(1 << 20).toRadixString(36)}';
      final (job, questions) = set.toJob(
        jobId: jobId,
        language: language,
        description: description,
        createdAtMs: now,
      );
      await db.saveJob(job, questions, nowMs: now);
      unawaited(ref.read(syncControllerProvider.notifier).sync());
      if (ref.mounted) state = const NewJobState();
      return jobId;
    } on CoachException catch (e) {
      if (ref.mounted) state = NewJobState(error: e.message);
      return null;
    }
  }
}

final jobActionsProvider = Provider<JobActions>(JobActions.new);

class JobActions {
  JobActions(this._ref);

  final Ref _ref;

  /// Deletes the job and its questions on every device. Sessions stay.
  Future<void> delete(String jobId) async {
    await _ref.read(appDatabaseProvider).deleteJob(jobId, nowMs: DateTime.now().millisecondsSinceEpoch);
    unawaited(_ref.read(syncControllerProvider.notifier).sync());
  }
}
