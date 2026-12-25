import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/core/speech/speech_metrics.dart';

List<AmplitudeSample> levels(List<double> dbfsEvery500ms) => [
      for (var i = 0; i < dbfsEvery500ms.length; i++)
        AmplitudeSample(Duration(milliseconds: i * 500), dbfsEvery500ms[i]),
    ];

const loud = -20.0;
const quiet = -55.0;

void main() {
  group('filler words', () {
    test('counts English phrase fillers as whole words', () {
      final m = SpeechMetrics.analyze(
        transcript: 'Um, basically I mean the app was, you know, basically fast.',
        language: PracticeLanguage.en,
        duration: const Duration(seconds: 60),
      );
      expect(m.fillers, {'um': 1, 'basically': 2, 'i mean': 1, 'you know': 1});
      expect(m.fillerCount, 5);
    });

    test('counts French fillers regardless of accents and case', () {
      final m = SpeechMetrics.analyze(
        transcript: "Euh, du coup j'ai... En fait, du coup, on a livré. Genre en gros c'était bien.",
        language: PracticeLanguage.fr,
        duration: const Duration(seconds: 60),
      );
      expect(m.fillers, {'euh': 1, 'du coup': 2, 'en fait': 1, 'genre': 1, 'en gros': 1});
    });

    test('does not match fillers inside other words', () {
      final m = SpeechMetrics.analyze(
        transcript: 'The benchmark was generic and the bahamas trip was over.',
        language: PracticeLanguage.fr,
        duration: const Duration(seconds: 60),
      );
      expect(m.fillers, isEmpty);
    });

    test('uses only the lexicon of the answer language', () {
      final m = SpeechMetrics.analyze(
        transcript: 'basically du coup',
        language: PracticeLanguage.en,
        duration: const Duration(seconds: 10),
      );
      expect(m.fillers, {'basically': 1});
    });

    test('counts back-to-back repetitions', () {
      expect(SpeechMetrics.countFillers('euh euh euh oui', ['euh']), {'euh': 3});
    });

    test('fillers per 100 words', () {
      final m = SpeechMetrics.analyze(
        transcript: 'um ${List.filled(9, 'word').join(' ')}',
        language: PracticeLanguage.en,
        duration: const Duration(seconds: 10),
      );
      expect(m.fillersPer100Words, 10);
    });
  });

  test('filler level uses fillers per 100 words', () {
    expect(FillerLevel.of(0), FillerLevel.low);
    expect(FillerLevel.of(2), FillerLevel.low);
    expect(FillerLevel.of(2.1), FillerLevel.some);
    expect(FillerLevel.of(5), FillerLevel.some);
    expect(FillerLevel.of(5.1), FillerLevel.many);
  });

  group('pace', () {
    test('words per minute use speaking time', () {
      final m = SpeechMetrics.analyze(
        transcript: List.filled(130, 'word').join(' '),
        language: PracticeLanguage.en,
        duration: const Duration(seconds: 70),
        pauses: const PauseAnalysis(speakingTime: Duration(seconds: 60), longPauses: []),
      );
      expect(m.wordsPerMinute, 130);
      expect(m.pace, Pace.good);
    });

    test('ranges differ by language', () {
      expect(Pace.of(165, PracticeLanguage.en), Pace.fast);
      expect(Pace.of(165, PracticeLanguage.fr), Pace.good);
      expect(Pace.of(100, PracticeLanguage.en), Pace.slow);
    });

    test('an empty answer has zero pace instead of dividing by zero', () {
      final m = SpeechMetrics.analyze(transcript: '', language: PracticeLanguage.en, duration: Duration.zero);
      expect(m.wordsPerMinute, 0);
      expect(m.fillersPer100Words, 0);
    });
  });

  test('answer length uses the 45 second to 2 minute range', () {
    expect(AnswerLength.of(const Duration(seconds: 44)), AnswerLength.tooShort);
    expect(AnswerLength.of(const Duration(seconds: 45)), AnswerLength.good);
    expect(AnswerLength.of(const Duration(seconds: 120)), AnswerLength.good);
    expect(AnswerLength.of(const Duration(seconds: 121)), AnswerLength.tooLong);
  });

  group('PauseDetector', () {
    test('finds a long pause and removes it from speaking time', () {
      // 2 s speech, 2.5 s silence, 1.5 s speech.
      final result = PauseDetector.analyze(levels([
        loud, loud, loud, loud, loud,
        quiet, quiet, quiet, quiet, quiet,
        loud, loud, loud, loud,
      ]));

      expect(result.longPauses, [const Duration(milliseconds: 2500)]);
      expect(result.speakingTime, const Duration(milliseconds: 4000));
    });

    test('short breaths are not long pauses', () {
      final result = PauseDetector.analyze(levels([loud, loud, quiet, quiet, loud, loud]));

      expect(result.longPauses, isEmpty);
      expect(result.speakingTime, const Duration(milliseconds: 2500));
    });

    test('ignores silence before the first and after the last word', () {
      final result = PauseDetector.analyze(levels([
        quiet, quiet, quiet, quiet, quiet, quiet,
        loud, loud, loud,
        quiet, quiet, quiet, quiet, quiet, quiet,
      ]));

      expect(result.longPauses, isEmpty);
      expect(result.speakingTime, const Duration(seconds: 1));
    });

    test('a silent recording has no speaking time', () {
      final result = PauseDetector.analyze(levels([quiet, quiet, quiet]));
      expect(result.speakingTime, Duration.zero);
    });

    test('feeds pause data into the metrics', () {
      final pauses = PauseDetector.analyze(levels([
        loud, loud, quiet, quiet, quiet, quiet, quiet, loud, loud,
      ]));
      final m = SpeechMetrics.analyze(
        transcript: 'one two three four',
        language: PracticeLanguage.en,
        duration: const Duration(seconds: 5),
        pauses: pauses,
      );

      expect(m.longPauses, 1);
      expect(m.speakingTime, const Duration(milliseconds: 1500));
    });
  });

  test('round-trips through JSON', () {
    final m = SpeechMetrics.analyze(
      transcript: 'euh du coup on a livré, du coup',
      language: PracticeLanguage.fr,
      duration: const Duration(seconds: 70),
      pauses: const PauseAnalysis(speakingTime: Duration(seconds: 61), longPauses: [Duration(seconds: 3)]),
    );
    final restored = SpeechMetrics.fromJson(m.toJson());

    expect(restored.toJson(), m.toJson());
    expect(restored.fillers, {'euh': 1, 'du coup': 2});
    expect(restored.speakingTime, const Duration(seconds: 61));
  });
}
