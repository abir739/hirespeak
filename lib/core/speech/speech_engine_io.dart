import 'dart:async';
import 'dart:io';

import 'package:whisper_ggml/whisper_ggml.dart';

import '../../data/models/practice_language.dart';
import 'speech_engine.dart';
import 'verified_download.dart';

/// Android: transcribes the recorded file on the device with Whisper.
SpeechEngine createSpeechEngine() => WhisperSpeechEngine(WhisperModel.base);

class WhisperSpeechEngine implements SpeechEngine {
  WhisperSpeechEngine(this._whisperModel) : model = WhisperSpeechModel(_whisperModel);

  final WhisperModel _whisperModel;
  final WhisperController _controller = WhisperController();

  @override
  final WhisperSpeechModel model;

  @override
  bool get hasLiveText => false;

  @override
  Stream<String> get liveText => const Stream.empty();

  @override
  Future<void> begin(PracticeLanguage language) async {}

  @override
  Future<String> finish({
    required PracticeLanguage language,
    String? audioPath,
    void Function(int percent)? onProgress,
  }) async {
    if (audioPath == null) throw const TranscriptionException('No recording to transcribe.');
    if (!await model.isDownloaded()) {
      throw const TranscriptionException('Download the speech model first (Profile → Speech model).');
    }

    final result = await _controller.transcribe(
      model: _whisperModel,
      audioPath: audioPath,
      lang: language.code,
      // Stops a misheard phrase from repeating through a long answer.
      maxContext: 0,
      suppressNonSpeechTokens: true,
      onProgress: onProgress,
    );
    if (result == null) throw const TranscriptionException('Transcription failed. Please try again.');
    return result.transcription.text.trim();
  }

  @override
  Future<void> cancel() async {}
}

class WhisperSpeechModel implements SpeechModel {
  WhisperSpeechModel(this._model);

  final WhisperModel _model;
  final WhisperController _controller = WhisperController();
  Future<void>? _download;

  @override
  String get displayName => 'Whisper ${_model.modelName}';

  @override
  int get sizeBytes => _model.sizeBytes;

  Future<File> _file() async => File(await _controller.getPath(_model));

  @override
  Future<bool> isDownloaded() async {
    final file = await _file();
    return await file.exists() && await file.length() == _model.sizeBytes;
  }

  @override
  Future<void> download({void Function(double progress)? onProgress}) {
    // Several screens may ask at once; they share one download.
    return _download ??= _downloadOnce(onProgress).whenComplete(() => _download = null);
  }

  Future<void> _downloadOnce(void Function(double progress)? onProgress) async {
    if (await isDownloaded()) return;
    await verifiedDownload(
      _model.modelUri,
      await _file(),
      expectedSize: _model.sizeBytes,
      expectedSha256: _model.sha256,
      onProgress: onProgress,
    );
  }

  @override
  Future<void> delete() async {
    final file = await _file();
    if (await file.exists()) await file.delete();
  }
}
