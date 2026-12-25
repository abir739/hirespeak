import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/speech/answer_recorder.dart';
import '../../../core/speech/recording_files.dart';
import '../../../core/speech/speech_engine.dart';
import '../../../core/speech/speech_metrics.dart';
import '../../../core/speech/speech_providers.dart';
import '../../../data/data_providers.dart';
import '../../../data/models/question.dart';
import '../../../data/models/session_result.dart';
import 'feedback_engine.dart';
import 'question_bank_provider.dart';

enum PracticePhase {
  /// Waiting for the user to record or type.
  ready,
  recording,

  /// Turning the recording into text.
  transcribing,

  /// The transcript can be corrected before finishing.
  review,
}

class PracticeSessionState {
  const PracticeSessionState({
    this.phase = PracticePhase.ready,
    this.elapsed = Duration.zero,
    this.level,
    this.liveText = '',
    this.transcript = '',
    this.progress,
    this.recorded,
    this.notice,
    this.error,
  });

  final PracticePhase phase;

  /// Recording time so far.
  final Duration elapsed;

  /// Microphone level in dBFS while recording.
  final double? level;

  /// Live captions, on platforms that have them.
  final String liveText;

  final String transcript;

  /// Transcription progress from 0 to 100.
  final int? progress;

  /// The finished recording, kept until the session is saved or retaken.
  final RecordedAnswer? recorded;

  /// Information that doesn't stop the user, such as captions being
  /// unavailable.
  final String? notice;

  final String? error;

  PracticeSessionState copyWith({
    PracticePhase? phase,
    Duration? elapsed,
    double? level,
    String? liveText,
    String? transcript,
    int? Function()? progress,
    RecordedAnswer? recorded,
    String? Function()? notice,
    String? Function()? error,
  }) {
    return PracticeSessionState(
      phase: phase ?? this.phase,
      elapsed: elapsed ?? this.elapsed,
      level: level ?? this.level,
      liveText: liveText ?? this.liveText,
      transcript: transcript ?? this.transcript,
      progress: progress == null ? this.progress : progress(),
      recorded: recorded ?? this.recorded,
      notice: notice == null ? this.notice : notice(),
      error: error == null ? this.error : error(),
    );
  }
}

/// One attempt at a question: record, transcribe, correct, save.
final practiceSessionProvider =
    NotifierProvider.autoDispose.family<PracticeSessionController, PracticeSessionState, String>(
  PracticeSessionController.new,
);

class PracticeSessionController extends Notifier<PracticeSessionState> {
  PracticeSessionController(this.questionId);

  final String questionId;

  /// Recording stops by itself after this long.
  static const maxDuration = Duration(minutes: 3);

  AnswerRecorder? _recorder;
  StreamSubscription<double>? _levelSub;
  StreamSubscription<String>? _liveSub;
  Timer? _ticker;
  final Stopwatch _clock = Stopwatch();
  String? _sessionId;
  bool _starting = false;

  // Plain fields, because teardown runs when ref can no longer be used.
  late final SpeechEngine _engine = ref.read(speechEngineProvider);
  bool _recording = false;
  String? _unsavedPath;

  Question get _question {
    final question = ref.read(questionBankProvider).byId(questionId);
    if (question == null) throw StateError('Unknown question "$questionId"');
    return question;
  }

  @override
  PracticeSessionState build() {
    _engine; // Read now: teardown can't read providers.
    ref.onDispose(_teardown);
    return const PracticeSessionState();
  }

  Future<void> start() async {
    if (state.phase != PracticePhase.ready || _starting) return;
    _starting = true;
    try {
      await _start();
    } finally {
      _starting = false;
    }
  }

  Future<void> _start() async {
    if (!ref.read(speechModelProvider).isReady) {
      state = state.copyWith(error: () => 'Download the speech model first.');
      return;
    }
    final recorder = _recorder ??= ref.read(answerRecorderFactoryProvider)();
    if (!await recorder.hasPermission()) {
      if (!ref.mounted) return;
      state = state.copyWith(
        error: () => 'HireSpeak needs the microphone to record. Allow it in your settings, or type your answer.',
      );
      return;
    }

    final id = _randomId();
    try {
      await recorder.start(fileName: '$id.wav');
    } catch (e) {
      debugPrint('Recording failed to start: $e');
      if (ref.mounted) state = state.copyWith(error: () => 'Could not start recording. Please try again.');
      return;
    }
    _recording = true;
    _sessionId = id;
    if (!ref.mounted) return;

    // Without captions the recording still works; the user types instead.
    String? notice;
    try {
      await _engine.begin(_question.language);
    } on TranscriptionException catch (e) {
      notice = '${e.message} You can type your answer after recording.';
    }
    if (!ref.mounted) return;

    _levelSub = recorder.level.listen((db) => state = state.copyWith(level: db));
    _liveSub = _engine.liveText.listen((text) => state = state.copyWith(liveText: text));
    _clock
      ..reset()
      ..start();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      state = state.copyWith(elapsed: _clock.elapsed);
      if (_clock.elapsed >= maxDuration) unawaited(stop());
    });
    state = PracticeSessionState(phase: PracticePhase.recording, notice: notice);
  }

  Future<void> stop() async {
    if (state.phase != PracticePhase.recording) return;
    _ticker?.cancel();
    _clock.stop();
    unawaited(_levelSub?.cancel());

    final recorded = await _recorder!.stop();
    _recording = false;
    _unsavedPath = recorded.audioPath;
    if (!ref.mounted) return;
    state = state.copyWith(
      phase: PracticePhase.transcribing,
      elapsed: recorded.duration,
      recorded: recorded,
      progress: () => _engine.hasLiveText ? null : 0,
    );

    var transcript = state.liveText;
    String? error;
    try {
      transcript = await _engine.finish(
        language: _question.language,
        audioPath: recorded.audioPath,
        onProgress: (p) {
          if (ref.mounted) state = state.copyWith(progress: () => p);
        },
      );
    } on TranscriptionException catch (e) {
      error = e.message;
    } catch (e) {
      debugPrint('Transcription failed: $e');
      error = 'Transcription failed. You can type your answer or retake it.';
    }
    unawaited(_liveSub?.cancel());
    if (!ref.mounted) return;

    if (error == null && transcript.trim().isEmpty) {
      error = 'No words were recognized. Check the microphone, or type your answer.';
    }
    state = state.copyWith(
      phase: PracticePhase.review,
      transcript: transcript,
      progress: () => null,
      error: () => error,
    );
  }

  /// Skips recording and goes straight to typing an answer.
  void typeInstead() {
    if (state.phase != PracticePhase.ready) return;
    state = state.copyWith(phase: PracticePhase.review, error: () => null);
  }

  void setTranscript(String transcript) {
    state = state.copyWith(transcript: transcript);
  }

  /// Throws the current attempt away and starts over.
  Future<void> retake() async {
    if (state.phase == PracticePhase.recording) {
      _ticker?.cancel();
      _clock.stop();
      unawaited(_levelSub?.cancel());
      unawaited(_liveSub?.cancel());
      await _engine.cancel();
      await _recorder?.cancel();
      _recording = false;
    } else {
      await _deleteUnsavedRecording();
    }
    _sessionId = null;
    if (ref.mounted) state = const PracticeSessionState();
  }

  /// Scores and saves the answer; returns the new session's id.
  Future<String?> finish() async {
    final transcript = state.transcript.trim();
    if (state.phase != PracticePhase.review || transcript.isEmpty) return null;

    final question = _question;
    final recorded = state.recorded;
    final eval = const FeedbackEngine().evaluate(question: question, transcript: transcript);
    final metrics = recorded == null
        ? null
        : SpeechMetrics.analyze(
            transcript: transcript,
            language: question.language,
            duration: recorded.duration,
            pauses: recorded.levels.isEmpty ? null : PauseDetector.analyze(recorded.levels),
          );

    final session = SessionResult(
      sessionId: _sessionId ?? _randomId(),
      questionId: questionId,
      transcript: transcript,
      coveredKeywords: eval.coveredKeywords,
      missingKeywords: eval.missingKeywords,
      score: eval.score,
      timestampMs: DateTime.now().millisecondsSinceEpoch,
      durationSec: recorded?.duration.inSeconds ?? 0,
      metrics: metrics,
    );

    await ref.read(sessionActionsProvider).record(session, audioPath: recorded?.audioPath);
    // The recording now belongs to the saved session.
    _sessionId = null;
    _unsavedPath = null;
    if (ref.mounted) state = const PracticeSessionState();
    return session.sessionId;
  }

  Future<void> _deleteUnsavedRecording() async {
    final path = _unsavedPath;
    _unsavedPath = null;
    if (path != null) await RecordingFiles.delete(path);
  }

  void _teardown() {
    _ticker?.cancel();
    unawaited(_levelSub?.cancel());
    unawaited(_liveSub?.cancel());
    final recorder = _recorder;
    final recording = _recording;
    final unsaved = _unsavedPath;
    unawaited(() async {
      if (recording) {
        await _engine.cancel();
        await recorder?.cancel();
      }
      if (unsaved != null) await RecordingFiles.delete(unsaved);
      await recorder?.dispose();
    }());
  }

  static String _randomId() {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final r = Random.secure();
    return List.generate(12, (_) => chars[r.nextInt(chars.length)]).join();
  }
}
