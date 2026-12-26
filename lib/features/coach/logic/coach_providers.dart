import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/firebase/auth_providers.dart';
import '../../../core/services/firebase/firebase_init.dart';
import '../../../data/data_providers.dart';
import '../../../data/models/question.dart';
import '../../../data/models/session_result.dart';
import '../../../data/models/stored_coach_review.dart';
import 'answer_coach.dart';
import 'coach_prompt.dart';
import 'coach_review.dart';
import 'gemini_answer_coach.dart';

/// The AI coach, or null when this build can't call it: Firebase isn't
/// configured on this platform, or the build has no App Check secret.
final answerCoachProvider = Provider<AnswerCoach?>((ref) {
  if (!ref.watch(firebaseReadyProvider) || !FirebaseInit.appCheckActive) return null;
  return geminiAnswerCoach();
});

/// Whether the user accepted, on this device, that answer text is sent to
/// the AI service.
final aiConsentProvider = StreamProvider<bool>((ref) {
  return ref.watch(appDatabaseProvider).watchAiConsent();
});

/// The saved review of a session, or null.
final coachReviewProvider = StreamProvider.family<CoachReview?, String>((ref, sessionId) {
  return ref.watch(appDatabaseProvider).watchCoachReview(sessionId).map((stored) {
    if (stored == null) return null;
    try {
      return CoachReview.fromJson(stored.json);
    } on FormatException catch (e) {
      // A review saved by an older version that no longer parses: ask again.
      debugPrint('Ignoring an unreadable coach review: $e');
      return null;
    }
  });
});

/// Asking the coach about one session. The review itself is read from
/// [coachReviewProvider] once it is saved.
final coachRequestProvider =
    NotifierProvider.autoDispose.family<CoachRequestController, CoachRequestState, String>(CoachRequestController.new);

class CoachRequestState {
  const CoachRequestState({this.loading = false, this.error});

  final bool loading;

  /// A message for the user when the last request failed.
  final String? error;
}

class CoachRequestController extends Notifier<CoachRequestState> {
  CoachRequestController(this.sessionId);

  final String sessionId;

  @override
  CoachRequestState build() => const CoachRequestState();

  Future<void> acceptAiUse() async {
    await ref.read(appDatabaseProvider).writeAiConsent(true, nowMs: DateTime.now().millisecondsSinceEpoch);
  }

  Future<void> request({required SessionResult session, required Question question}) async {
    if (state.loading) return;
    final coach = ref.read(answerCoachProvider);
    if (coach == null) {
      state = const CoachRequestState(error: 'The AI coach needs Firebase, which is not set up in this build.');
      return;
    }
    if (session.transcript.trim().isEmpty) {
      state = const CoachRequestState(error: 'There is no answer to review.');
      return;
    }

    state = const CoachRequestState(loading: true);
    final db = ref.read(appDatabaseProvider);
    try {
      final result = await coach.review(CoachRequest(question: question, transcript: session.transcript));
      await db.saveCoachReview(
        sessionId,
        StoredCoachReview(
          json: result.review.toJson(),
          model: result.model,
          createdAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      if (ref.mounted) state = const CoachRequestState();
    } on CoachException catch (e) {
      if (ref.mounted) state = CoachRequestState(error: e.message);
    }
  }
}
