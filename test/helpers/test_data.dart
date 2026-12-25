import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:hirespeak/core/speech/speech_metrics.dart';
import 'package:hirespeak/data/local/app_database.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/session_result.dart';

/// An empty in-memory database. Streams close synchronously so widget tests
/// don't end with pending timers.
AppDatabase memoryDatabase() => AppDatabase(
      DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
    );

SessionResult session(
  String id, {
  String questionId = 'en_hr_about_you',
  int score = 70,
  DateTime? at,
  SpeechMetrics? metrics,
}) {
  return SessionResult(
    sessionId: id,
    questionId: questionId,
    transcript: 'transcript $id',
    coveredKeywords: const ['team'],
    missingKeywords: const ['release'],
    score: score,
    timestampMs: (at ?? DateTime(2027, 1, 10, 12)).millisecondsSinceEpoch,
    durationSec: 60,
    metrics: metrics,
  );
}

SpeechMetrics sampleMetrics() => const SpeechMetrics(
      language: PracticeLanguage.en,
      wordCount: 150,
      duration: Duration(seconds: 70),
      speakingTime: Duration(seconds: 60),
      fillers: {'um': 3, 'you know': 1},
      longPauses: 2,
    );
