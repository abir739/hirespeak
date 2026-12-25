import '../../core/speech/speech_metrics.dart';

class SessionResult {
  const SessionResult({
    required this.sessionId,
    required this.questionId,
    required this.transcript,
    required this.coveredKeywords,
    required this.missingKeywords,
    required this.score,
    required this.timestampMs,
    required this.durationSec,
    this.metrics,
  });

  final String sessionId;
  final String questionId;
  final String transcript;
  final List<String> coveredKeywords;
  final List<String> missingKeywords;
  final int score; // 0..100
  final int timestampMs;
  final int durationSec;

  /// How the answer was delivered (pace, fillers, pauses). Null for
  /// sessions saved before speaking metrics existed.
  final SpeechMetrics? metrics;

  Map<String, Object?> toJson() => {
        'sessionId': sessionId,
        'questionId': questionId,
        'transcript': transcript,
        'coveredKeywords': coveredKeywords,
        'missingKeywords': missingKeywords,
        'score': score,
        'timestampMs': timestampMs,
        'durationSec': durationSec,
        if (metrics != null) 'metrics': metrics!.toJson(),
      };

  static SessionResult fromJson(Map<String, Object?> json) => SessionResult(
        sessionId: json['sessionId'] as String,
        questionId: json['questionId'] as String,
        transcript: json['transcript'] as String,
        coveredKeywords: (json['coveredKeywords'] as List).cast<String>(),
        missingKeywords: (json['missingKeywords'] as List).cast<String>(),
        score: (json['score'] as num).round(),
        timestampMs: (json['timestampMs'] as num).round(),
        durationSec: (json['durationSec'] as num).round(),
        metrics: json['metrics'] == null
            ? null
            : SpeechMetrics.fromJson((json['metrics'] as Map).cast<String, Object?>()),
      );
}

