import '../text/text_normalizer.dart';
import '../../data/models/practice_language.dart';

/// Filler words and phrases per language.
///
/// Single sounds like "um" or "euh" are listed, but speech recognizers often
/// drop them from transcripts, so phrase fillers ("du coup", "basically") are
/// the most reliable signal. Ambiguous words such as "like", "so", "quoi" or
/// "voilà" are left out on purpose: they are fillers only in some sentences.
class FillerLexicon {
  const FillerLexicon._();

  static const english = [
    'um', 'uh', 'er', 'erm', 'hmm',
    'you know', 'i mean', 'basically', 'actually', 'literally',
    'kind of', 'sort of', 'or something',
  ];

  static const french = [
    'euh', 'heu', 'hum', 'ben', 'bah',
    'du coup', 'en fait', 'genre', 'en gros', 'tu vois', 'disons', 'bref',
    'en quelque sorte', 'on va dire',
  ];

  static List<String> forLanguage(PracticeLanguage language) => switch (language) {
        PracticeLanguage.en => english,
        PracticeLanguage.fr => french,
      };
}

/// How long an answer lasted compared with the target for interview answers.
enum AnswerLength {
  tooShort('Too short: aim for at least 45 seconds'),
  good('Good length'),
  tooLong('Too long: try to finish within 2 minutes');

  const AnswerLength(this.advice);

  final String advice;

  static const minGood = Duration(seconds: 45);
  static const maxGood = Duration(minutes: 2);

  static AnswerLength of(Duration duration) {
    if (duration < minGood) return tooShort;
    if (duration > maxGood) return tooLong;
    return good;
  }
}

enum Pace {
  slow('A bit slow: try to keep a steady rhythm'),
  good('Good pace'),
  fast('A bit fast: slow down and breathe between ideas');

  const Pace(this.advice);

  final String advice;

  /// Comfortable interview pace in words per minute. French uses more,
  /// shorter words, so its range is slightly higher. These are guidance
  /// values for learners, not strict rules.
  static (int, int) goodRange(PracticeLanguage language) => switch (language) {
        PracticeLanguage.en => (110, 160),
        PracticeLanguage.fr => (120, 170),
      };

  static Pace of(double wordsPerMinute, PracticeLanguage language) {
    final (low, high) = goodRange(language);
    if (wordsPerMinute < low) return slow;
    if (wordsPerMinute > high) return fast;
    return good;
  }
}

/// Speaking metrics for one answer, computed on the device.
/// How often filler words came up, per 100 words.
enum FillerLevel {
  low('Few fillers: clear delivery'),
  some('Some fillers: a short silent pause works better than "um"'),
  many('Many fillers: pause silently instead, it sounds more confident');

  const FillerLevel(this.advice);

  final String advice;

  static FillerLevel of(double per100Words) {
    if (per100Words <= 2) return low;
    if (per100Words <= 5) return some;
    return many;
  }
}

class SpeechMetrics {
  const SpeechMetrics({
    required this.language,
    required this.wordCount,
    required this.duration,
    required this.speakingTime,
    required this.fillers,
    required this.longPauses,
  });

  final PracticeLanguage language;
  final int wordCount;

  /// From the start to the end of the answer.
  final Duration duration;

  /// Time actually spent speaking, without long pauses. Equal to [duration]
  /// when no audio levels were available.
  final Duration speakingTime;

  /// Count per filler word or phrase that occurred at least once.
  final Map<String, int> fillers;

  /// Silences of [PauseDetector.minPause] or longer.
  final int longPauses;

  int get fillerCount => fillers.values.fold(0, (sum, n) => sum + n);

  /// Words per minute of speaking time; 0 when nothing was said.
  double get wordsPerMinute {
    final seconds = speakingTime.inMilliseconds / 1000;
    return seconds <= 0 ? 0 : wordCount * 60 / seconds;
  }

  /// Fillers per 100 words, comparable between short and long answers.
  double get fillersPer100Words => wordCount == 0 ? 0 : fillerCount * 100 / wordCount;

  FillerLevel get fillerLevel => FillerLevel.of(fillersPer100Words);

  AnswerLength get length => AnswerLength.of(duration);

  Pace get pace => Pace.of(wordsPerMinute, language);

  Map<String, Object?> toJson() => {
        'language': language.code,
        'wordCount': wordCount,
        'durationMs': duration.inMilliseconds,
        'speakingTimeMs': speakingTime.inMilliseconds,
        'fillers': fillers,
        'longPauses': longPauses,
      };

  static SpeechMetrics fromJson(Map<String, Object?> json) => SpeechMetrics(
        language: PracticeLanguage.fromCode(json['language'] as String),
        wordCount: (json['wordCount'] as num).round(),
        duration: Duration(milliseconds: (json['durationMs'] as num).round()),
        speakingTime: Duration(milliseconds: (json['speakingTimeMs'] as num).round()),
        fillers: {
          for (final e in ((json['fillers'] as Map?) ?? const {}).entries) e.key as String: (e.value as num).round(),
        },
        longPauses: (json['longPauses'] as num).round(),
      );

  static SpeechMetrics analyze({
    required String transcript,
    required PracticeLanguage language,
    required Duration duration,
    PauseAnalysis? pauses,
  }) {
    final normalized = TextNormalizer.normalize(transcript);
    return SpeechMetrics(
      language: language,
      wordCount: TextNormalizer.wordCount(normalized),
      duration: duration,
      speakingTime: pauses?.speakingTime ?? duration,
      fillers: countFillers(normalized, FillerLexicon.forLanguage(language)),
      longPauses: pauses?.longPauses.length ?? 0,
    );
  }

  /// Counts whole-word occurrences of each filler in normalized text.
  static Map<String, int> countFillers(String normalizedText, List<String> fillers) {
    final padded = ' $normalizedText ';
    final counts = <String, int>{};
    for (final filler in fillers) {
      final needle = ' ${TextNormalizer.normalize(filler)} ';
      var count = 0;
      var index = padded.indexOf(needle);
      while (index != -1) {
        count++;
        // Step past the word but keep its trailing space for the next match.
        index = padded.indexOf(needle, index + needle.length - 1);
      }
      if (count > 0) counts[filler] = count;
    }
    return counts;
  }
}

/// Microphone level at one moment of a recording, in dBFS (0 is the loudest
/// possible, silence is around -60 or lower).
class AmplitudeSample {
  const AmplitudeSample(this.at, this.dbfs);

  final Duration at;
  final double dbfs;
}

class PauseAnalysis {
  const PauseAnalysis({required this.speakingTime, required this.longPauses});

  final Duration speakingTime;
  final List<Duration> longPauses;
}

/// Finds silences in a series of microphone levels.
class PauseDetector {
  const PauseDetector._();

  /// Levels below this count as silence.
  static const silenceThresholdDb = -40.0;

  /// Silences this long or longer count as long pauses and are removed from
  /// the speaking time.
  static const minPause = Duration(seconds: 2);

  /// [samples] must be sorted by time. Leading and trailing silence (before
  /// the first word and after the last) is ignored.
  static PauseAnalysis analyze(
    List<AmplitudeSample> samples, {
    double thresholdDb = silenceThresholdDb,
    Duration minimumPause = minPause,
  }) {
    final firstVoice = samples.indexWhere((s) => s.dbfs >= thresholdDb);
    if (firstVoice == -1) return const PauseAnalysis(speakingTime: Duration.zero, longPauses: []);
    final lastVoice = samples.lastIndexWhere((s) => s.dbfs >= thresholdDb);

    final pauses = <Duration>[];
    Duration? silenceStart;
    for (var i = firstVoice; i <= lastVoice; i++) {
      final sample = samples[i];
      if (sample.dbfs < thresholdDb) {
        silenceStart ??= sample.at;
      } else if (silenceStart != null) {
        final silence = sample.at - silenceStart;
        if (silence >= minimumPause) pauses.add(silence);
        silenceStart = null;
      }
    }

    final voicedSpan = samples[lastVoice].at - samples[firstVoice].at;
    final paused = pauses.fold(Duration.zero, (sum, p) => sum + p);
    return PauseAnalysis(speakingTime: voicedSpan - paused, longPauses: pauses);
  }
}
