import 'dart:async';
import 'dart:io';

import 'package:hirespeak/core/speech/answer_recorder.dart';
import 'package:hirespeak/core/speech/speech_engine.dart';
import 'package:hirespeak/core/speech/speech_metrics.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/question.dart';
import 'package:hirespeak/data/questions/question_bank.dart';

const questionId = 'en_hr_test';

final bank = QuestionBank([
  const Question(
    id: questionId,
    language: PracticeLanguage.en,
    category: QuestionCategory.hr,
    text: 'Tell me about yourself.',
    modelAnswer: 'I build mobile apps with Flutter.',
    keywords: ['mobile', 'flutter'],
  ),
]);

/// Records nothing; with [audioFile] it writes a small file there, as a real
/// recording would. Widget tests leave it out: real file I/O doesn't
/// complete inside their fake async zone.
class FakeRecorder implements AnswerRecorder {
  FakeRecorder([this.audioFile]);

  final File? audioFile;
  String get audioPath => audioFile?.path ?? 'no-file/answer.wav';
  bool permission = true;
  bool started = false;
  bool cancelled = false;
  bool disposed = false;
  final level0 = StreamController<double>.broadcast();

  @override
  Future<bool> hasPermission() async => permission;

  @override
  Future<void> start({required String fileName}) async {
    started = true;
    await audioFile?.writeAsBytes([1, 2, 3]);
  }

  @override
  Stream<double> get level => level0.stream;

  @override
  Future<RecordedAnswer> stop() async => RecordedAnswer(
        audioPath: audioPath,
        duration: const Duration(seconds: 60),
        levels: [
          for (var ms = 0; ms <= 60000; ms += 200)
            // Voice everywhere except a 3-second silence from 20 s to 23 s.
            AmplitudeSample(Duration(milliseconds: ms), ms > 20000 && ms < 23000 ? -55 : -20),
        ],
      );

  @override
  Future<void> cancel() async {
    cancelled = true;
    final file = audioFile;
    if (file != null && await file.exists()) await file.delete();
  }

  @override
  Future<void> dispose() async => disposed = true;
}

class FakeModel implements SpeechModel {
  bool downloaded = true;

  @override
  String get displayName => 'Fake';

  @override
  int get sizeBytes => 1000;

  @override
  Future<bool> isDownloaded() async => downloaded;

  @override
  Future<void> download({void Function(double progress)? onProgress}) async {
    onProgress?.call(1);
    downloaded = true;
  }

  @override
  Future<void> delete() async => downloaded = false;
}

class FakeEngine implements SpeechEngine {
  FakeEngine(this.model);

  @override
  final FakeModel model;

  String transcript = 'I build mobile apps, um, with Flutter for two years and I enjoy it a lot.';
  Object? error;
  final progress = <int>[];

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
    for (final p in [0, 50, 100]) {
      progress.add(p);
      onProgress?.call(p);
    }
    if (error != null) throw error!;
    return transcript;
  }

  @override
  Future<void> cancel() async {}
}

