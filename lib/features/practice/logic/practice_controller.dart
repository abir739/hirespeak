import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod/legacy.dart';

import '../../../data/models/session_result.dart';
import '../../../data/models/question.dart';
import '../../progress/logic/progress_provider.dart';
import 'feedback_engine.dart';
import 'question_bank_provider.dart';

class PracticeState {
  const PracticeState({
    required this.questionId,
    required this.isListening,
    required this.transcript,
    required this.error,
    required this.startedAtMs,
    required this.lastScore,
    required this.coveredKeywords,
    required this.missingKeywords,
  });

  final String questionId;
  final bool isListening;
  final String transcript;
  final String? error;
  final int? startedAtMs;
  final int? lastScore;
  final List<String> coveredKeywords;
  final List<String> missingKeywords;

  PracticeState copyWith({
    bool? isListening,
    String? transcript,
    String? error,
    int? startedAtMs,
    int? lastScore,
    List<String>? coveredKeywords,
    List<String>? missingKeywords,
  }) {
    return PracticeState(
      questionId: questionId,
      isListening: isListening ?? this.isListening,
      transcript: transcript ?? this.transcript,
      error: error,
      startedAtMs: startedAtMs ?? this.startedAtMs,
      lastScore: lastScore ?? this.lastScore,
      coveredKeywords: coveredKeywords ?? this.coveredKeywords,
      missingKeywords: missingKeywords ?? this.missingKeywords,
    );
  }
}

final practiceControllerProvider =
    StateNotifierProvider.family<PracticeController, PracticeState, String>((ref, questionId) {
  return PracticeController(ref, questionId);
});

class PracticeController extends StateNotifier<PracticeState> {
  PracticeController(this.ref, String questionId)
      : super(
          PracticeState(
            questionId: questionId,
            isListening: false,
            transcript: '',
            error: null,
            startedAtMs: null,
            lastScore: null,
            coveredKeywords: const [],
            missingKeywords: const [],
          ),
        );

  final Ref ref;
  final _feedback = const FeedbackEngine();

  Question get _question {
    final question = ref.read(questionBankProvider).byId(state.questionId);
    if (question == null) throw StateError('Unknown question "${state.questionId}"');
    return question;
  }

  void setTranscript(String transcript) {
    state = state.copyWith(transcript: transcript, error: null);
  }

  void setListening(bool listening) {
    if (listening && state.startedAtMs == null) {
      state = state.copyWith(isListening: true, startedAtMs: DateTime.now().millisecondsSinceEpoch, error: null);
    } else {
      state = state.copyWith(isListening: listening, error: null);
    }
  }

  SessionResult buildResultAndPersist() {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final started = state.startedAtMs ?? nowMs;
    final durationSec = ((nowMs - started) / 1000).round().clamp(0, 5 * 60);

    final eval = _feedback.evaluate(question: _question, transcript: state.transcript);
    final session = SessionResult(
      sessionId: _randomId(),
      questionId: state.questionId,
      transcript: state.transcript,
      coveredKeywords: eval.coveredKeywords,
      missingKeywords: eval.missingKeywords,
      score: eval.score,
      timestampMs: nowMs,
      durationSec: durationSec,
    );

    state = state.copyWith(
      lastScore: eval.score,
      coveredKeywords: eval.coveredKeywords,
      missingKeywords: eval.missingKeywords,
      error: null,
    );

    ref.read(progressProvider.notifier).recordSession(session);
    return session;
  }

  String _randomId() {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final r = Random();
    return List.generate(12, (_) => chars[r.nextInt(chars.length)]).join();
  }
}

