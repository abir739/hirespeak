import 'dart:async';

import 'package:record/record.dart';

import 'recording_files.dart';
import 'speech_metrics.dart';

/// The result of recording one answer.
class RecordedAnswer {
  const RecordedAnswer({required this.audioPath, required this.duration, required this.levels});

  /// A file path on Android, a temporary blob URL on the web.
  final String? audioPath;
  final Duration duration;

  /// Microphone levels over time, for pause detection.
  final List<AmplitudeSample> levels;
}

abstract interface class AnswerRecorder {
  Future<bool> hasPermission();

  /// Starts recording; [fileName] names the file on platforms with files.
  Future<void> start({required String fileName});

  /// Current microphone level in dBFS, for a live meter.
  Stream<double> get level;

  Future<RecordedAnswer> stop();

  /// Stops and throws the recording away.
  Future<void> cancel();

  Future<void> dispose();
}

/// Records 16 kHz mono WAV: the format Whisper reads without conversion.
class DeviceAnswerRecorder implements AnswerRecorder {
  static const levelInterval = Duration(milliseconds: 200);

  final AudioRecorder _recorder = AudioRecorder();
  final StreamController<double> _level = StreamController.broadcast();
  final List<AmplitudeSample> _levels = [];
  final Stopwatch _clock = Stopwatch();
  StreamSubscription<Amplitude>? _amplitudes;

  @override
  Stream<double> get level => _level.stream;

  @override
  Future<bool> hasPermission() => _recorder.hasPermission();

  @override
  Future<void> start({required String fileName}) async {
    _levels.clear();
    final path = await RecordingFiles.pathFor(fileName);
    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.wav, sampleRate: 16000, numChannels: 1),
      path: path,
    );
    _clock
      ..reset()
      ..start();
    _amplitudes = _recorder.onAmplitudeChanged(levelInterval).listen((a) {
      _levels.add(AmplitudeSample(_clock.elapsed, a.current));
      _level.add(a.current);
    });
  }

  @override
  Future<RecordedAnswer> stop() async {
    final path = await _recorder.stop();
    _clock.stop();
    await _amplitudes?.cancel();
    return RecordedAnswer(audioPath: path, duration: _clock.elapsed, levels: List.of(_levels));
  }

  @override
  Future<void> cancel() async {
    _clock.stop();
    await _amplitudes?.cancel();
    await _recorder.cancel();
  }

  @override
  Future<void> dispose() async {
    await _amplitudes?.cancel();
    await _level.close();
    await _recorder.dispose();
  }
}
