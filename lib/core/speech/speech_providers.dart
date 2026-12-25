import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'answer_recorder.dart';
import 'speech_engine.dart';

/// The platform's speech engine: Whisper on Android, browser captions on
/// the web.
final speechEngineProvider = Provider<SpeechEngine>((ref) => createSpeechEngine());

/// Makes a recorder for one practice session; the session disposes it.
final answerRecorderFactoryProvider = Provider<AnswerRecorder Function()>((ref) => DeviceAnswerRecorder.new);

/// Whether the on-device speech model is ready, and download progress.
class SpeechModelState {
  const SpeechModelState({this.needed = true, this.downloaded, this.progress, this.error});

  /// False when the engine needs no model (the web).
  final bool needed;

  /// Null while checking.
  final bool? downloaded;

  /// From 0 to 1 while downloading, otherwise null.
  final double? progress;

  final String? error;

  bool get isDownloading => progress != null;
  bool get isReady => !needed || downloaded == true;
}

final speechModelProvider = NotifierProvider<SpeechModelController, SpeechModelState>(SpeechModelController.new);

class SpeechModelController extends Notifier<SpeechModelState> {
  SpeechModel? get _model => ref.read(speechEngineProvider).model;

  @override
  SpeechModelState build() {
    final model = ref.watch(speechEngineProvider).model;
    if (model == null) return const SpeechModelState(needed: false);
    _check(model);
    return const SpeechModelState();
  }

  Future<void> _check(SpeechModel model) async {
    final downloaded = await model.isDownloaded();
    if (!state.isDownloading) state = SpeechModelState(downloaded: downloaded);
  }

  Future<void> download() async {
    final model = _model;
    if (model == null || state.isDownloading) return;
    state = const SpeechModelState(downloaded: false, progress: 0);
    try {
      await model.download(onProgress: (p) {
        // Chunks arrive thousands of times; redraw only every half percent.
        if (p - (state.progress ?? 0) >= 0.005 || p == 1) {
          state = SpeechModelState(downloaded: false, progress: p);
        }
      });
      state = const SpeechModelState(downloaded: true);
    } catch (e) {
      debugPrint('Model download failed: $e');
      state = SpeechModelState(
        downloaded: false,
        error: 'Download failed. Check your connection and try again.',
      );
    }
  }

  Future<void> delete() async {
    final model = _model;
    if (model == null || state.isDownloading) return;
    await model.delete();
    state = const SpeechModelState(downloaded: false);
  }
}
