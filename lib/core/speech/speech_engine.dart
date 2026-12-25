import '../../data/models/practice_language.dart';

export 'speech_engine_web.dart' if (dart.library.io) 'speech_engine_io.dart' show createSpeechEngine;

/// Turns a spoken answer into text. Each platform picks its own way:
///
/// - Android records first, then transcribes the file on the device with
///   Whisper. Nothing leaves the phone.
/// - The web shows the browser's live captions while the user speaks.
abstract interface class SpeechEngine {
  /// The on-device model this engine needs, or null when it needs none.
  SpeechModel? get model;

  /// Whether text appears while the user is still speaking.
  bool get hasLiveText;

  /// Called when recording starts. Live engines start listening here.
  Future<void> begin(PracticeLanguage language);

  /// Live text so far; empty for engines that transcribe afterwards.
  Stream<String> get liveText;

  /// Called after recording stops; returns the final transcript.
  ///
  /// [audioPath] is the recorded file, when the platform has one.
  /// [onProgress] receives 0–100 while an on-device model works.
  Future<String> finish({
    required PracticeLanguage language,
    String? audioPath,
    void Function(int percent)? onProgress,
  });

  /// Stops listening without producing a transcript.
  Future<void> cancel();
}

/// A speech recognition model that has to be downloaded once.
abstract interface class SpeechModel {
  /// Name shown to the user, such as "Whisper base".
  String get displayName;

  int get sizeBytes;

  Future<bool> isDownloaded();

  /// Downloads and verifies the model, reporting progress from 0 to 1.
  /// Throws if the download fails or the file is corrupted; retrying is
  /// safe.
  Future<void> download({void Function(double progress)? onProgress});

  Future<void> delete();
}

class TranscriptionException implements Exception {
  const TranscriptionException(this.message);

  final String message;

  @override
  String toString() => message;
}
