import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/core/speech/speech_engine.dart';
import 'package:hirespeak/core/speech/speech_providers.dart';
import 'package:hirespeak/data/data_providers.dart';
import 'package:hirespeak/data/local/app_database.dart';
import 'package:hirespeak/features/practice/logic/practice_controller.dart';
import 'package:hirespeak/features/practice/logic/question_bank_provider.dart';

import '../../helpers/speech_fakes.dart';
import '../../helpers/test_data.dart';

void main() {
  late AppDatabase db;
  late Directory dir;
  late FakeRecorder recorder;
  late FakeEngine engine;
  late ProviderContainer container;

  setUp(() async {
    db = memoryDatabase();
    dir = await Directory.systemTemp.createTemp('hirespeak_practice_');
    recorder = FakeRecorder(File('${dir.path}/answer.wav'));
    engine = FakeEngine(FakeModel());
    container = ProviderContainer(
      overrides: [
        builtInQuestionBankProvider.overrideWithValue(bank),
        appDatabaseProvider.overrideWithValue(db),
        speechEngineProvider.overrideWithValue(engine),
        answerRecorderFactoryProvider.overrideWithValue(() => recorder),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
    await dir.delete(recursive: true);
  });

  final provider = practiceSessionProvider(questionId);

  /// Keeps the auto-disposed session alive, as the screen does.
  Future<PracticeSessionController> open() async {
    container.listen(provider, (_, _) {});
    // Let the model check finish.
    container.read(speechModelProvider);
    await pumpEventQueue();
    return container.read(provider.notifier);
  }

  PracticeSessionState state() => container.read(provider);

  test('record, transcribe and save a session with metrics and audio', () async {
    final controller = await open();

    await controller.start();
    expect(state().phase, PracticePhase.recording);
    expect(recorder.started, isTrue);

    await controller.stop();
    expect(state().phase, PracticePhase.review);
    expect(state().transcript, engine.transcript);
    expect(engine.progress, [0, 50, 100]);

    final id = await controller.finish();
    expect(id, isNotNull);
    expect(state().phase, PracticePhase.ready);

    final saved = (await db.allSessions()).single;
    expect(saved.sessionId, id);
    expect(saved.coveredKeywords, ['flutter', 'mobile']);
    expect(saved.durationSec, 60);
    expect(saved.metrics!.fillers, {'um': 1});
    expect(saved.metrics!.longPauses, 1);
    expect(saved.metrics!.speakingTime, lessThan(const Duration(seconds: 60)));
    expect(await db.recordingPath(id!), recorder.audioPath);
    expect(await recorder.audioFile!.exists(), isTrue);
  });

  test('the corrected transcript is what gets scored', () async {
    final controller = await open();
    engine.transcript = 'I build mobile apps.';
    await controller.start();
    await controller.stop();

    controller.setTranscript('I build mobile apps with Flutter.');
    await controller.finish();

    expect((await db.allSessions()).single.coveredKeywords, ['flutter', 'mobile']);
  });

  test('recording needs the model', () async {
    engine.model.downloaded = false;
    final controller = await open();

    await controller.start();

    expect(state().phase, PracticePhase.ready);
    expect(state().error, contains('Download'));
    expect(recorder.started, isFalse);
  });

  test('a refused microphone explains what to do', () async {
    recorder.permission = false;
    final controller = await open();

    await controller.start();

    expect(state().phase, PracticePhase.ready);
    expect(state().error, contains('microphone'));
  });

  test('a failed transcription still lets the user type and save', () async {
    engine.error = const TranscriptionException('Transcription failed.');
    final controller = await open();
    await controller.start();
    await controller.stop();

    expect(state().phase, PracticePhase.review);
    expect(state().error, 'Transcription failed.');

    controller.setTranscript('I build mobile apps.');
    expect(await controller.finish(), isNotNull);
  });

  test('an empty transcript is flagged and cannot be saved', () async {
    engine.transcript = '';
    final controller = await open();
    await controller.start();
    await controller.stop();

    expect(state().error, contains('No words'));
    expect(await controller.finish(), isNull);
    expect(await db.allSessions(), isEmpty);
  });

  test('retaking deletes the unsaved recording', () async {
    final controller = await open();
    await controller.start();
    await controller.stop();
    expect(await recorder.audioFile!.exists(), isTrue);

    await controller.retake();

    expect(state().phase, PracticePhase.ready);
    expect(await recorder.audioFile!.exists(), isFalse);
  });

  test('cancelling while recording discards it', () async {
    final controller = await open();
    await controller.start();

    await controller.retake();

    expect(recorder.cancelled, isTrue);
    expect(state().phase, PracticePhase.ready);
  });

  test('typing instead saves a session without metrics or audio', () async {
    final controller = await open();
    controller.typeInstead();
    expect(state().phase, PracticePhase.review);

    controller.setTranscript('I build mobile apps.');
    final id = await controller.finish();

    final saved = (await db.allSessions()).single;
    expect(saved.metrics, isNull);
    expect(saved.durationSec, 0);
    expect(await db.recordingPath(id!), isNull);
  });

  test('leaving the screen deletes an unsaved recording', () async {
    final sub = container.listen(provider, (_, _) {});
    container.read(speechModelProvider);
    await pumpEventQueue();
    final controller = container.read(provider.notifier);
    await controller.start();
    await controller.stop();

    sub.close();
    await pumpEventQueue();

    expect(recorder.disposed, isTrue);
    expect(await recorder.audioFile!.exists(), isFalse);
  });

  test('saving keeps only the newest recordings', () async {
    for (var i = 0; i < SessionActions.keptRecordings + 2; i++) {
      final file = File('${dir.path}/old$i.wav')..writeAsBytesSync([0]);
      await db.saveRecording('old$i', file.path, nowMs: i);
    }

    final controller = await open();
    await controller.start();
    await controller.stop();
    await controller.finish();

    expect((await db.watchRecordedSessionIds().first).length, SessionActions.keptRecordings);
    expect(File('${dir.path}/old0.wav').existsSync(), isFalse);
    expect(File('${dir.path}/old2.wav').existsSync(), isFalse);
    expect(File('${dir.path}/old3.wav').existsSync(), isTrue);
  });
}
