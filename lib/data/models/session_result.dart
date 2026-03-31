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
  });

  final String sessionId;
  final String questionId;
  final String transcript;
  final List<String> coveredKeywords;
  final List<String> missingKeywords;
  final int score; // 0..100
  final int timestampMs;
  final int durationSec;

  Map<String, Object?> toJson() => {
        'sessionId': sessionId,
        'questionId': questionId,
        'transcript': transcript,
        'coveredKeywords': coveredKeywords,
        'missingKeywords': missingKeywords,
        'score': score,
        'timestampMs': timestampMs,
        'durationSec': durationSec,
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
      );
}

