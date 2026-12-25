import 'package:collection/collection.dart';

import '../../../core/text/text_normalizer.dart';
import '../../../data/models/question.dart';

class FeedbackResult {
  const FeedbackResult({
    required this.coveredKeywords,
    required this.missingKeywords,
    required this.score,
  });

  final List<String> coveredKeywords;
  final List<String> missingKeywords;
  final int score; // 0..100
}

class FeedbackEngine {
  const FeedbackEngine();

  FeedbackResult evaluate({
    required Question question,
    required String transcript,
  }) {
    final normalized = TextNormalizer.normalize(transcript);
    final covered = <String>[];
    final missing = <String>[];

    for (final kw in question.keywords) {
      final needle = TextNormalizer.normalize(kw);
      if (needle.isEmpty) continue;
      if (TextNormalizer.containsAtWordStart(normalized, needle)) {
        covered.add(kw);
      } else {
        missing.add(kw);
      }
    }

    final coverage = question.keywords.isEmpty ? 0.0 : (covered.length / question.keywords.length);
    final wordCount = TextNormalizer.wordCount(normalized);
    final lengthFactor = (wordCount / 55).clamp(0.0, 1.0); // ~55 words
    final penaltyForEmpty = normalized.isEmpty ? 0.0 : 1.0;

    final raw = (coverage * 70.0) + (lengthFactor * 30.0);
    final score = (raw * penaltyForEmpty).round().clamp(0, 100);

    return FeedbackResult(
      coveredKeywords: covered.sorted((a, b) => a.compareTo(b)),
      missingKeywords: missing.sorted((a, b) => a.compareTo(b)),
      score: score,
    );
  }
}
