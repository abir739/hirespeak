import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/features/coach/logic/coach_prompt.dart';
import 'package:hirespeak/features/coach/logic/coach_review.dart';

import 'coach_samples.dart';

void main() {
  CoachReview parse(Map<String, Object?> json, {String transcript = sampleTranscript}) =>
      CoachReview.fromModel(json, transcript: transcript);

  group('CoachReview.fromModel', () {
    test('reads a valid answer', () {
      final review = parse(sampleReviewJson());
      expect(review.summary, 'A clear answer with a concrete result.');
      expect(review.star!.task, StarLevel.weak);
      expect(review.star!.result, StarLevel.missing);
      expect(review.strengths, ['You named the technology.']);
      expect(review.corrections.single.kind, CorrectionKind.grammar);
      expect(review.improvedAnswer, contains('[number]'));
    });

    test('STAR is optional', () {
      expect(parse(sampleReviewJson(withStar: false)).star, isNull);
    });

    test('rejects missing fields, empty text and unknown values', () {
      for (final broken in <Map<String, Object?> Function(Map<String, Object?>)>[
        (j) => j..remove('summary'),
        (j) => j..['summary'] = '  ',
        (j) => j..['improvedAnswer'] = 42,
        (j) => j..['strengths'] = 'not a list',
        (j) => j..['star'] = {'situation': 'clear', 'task': 'great', 'action': 'clear', 'result': 'clear'},
        (j) => j
          ..['corrections'] = [
            {'original': 'a', 'corrected': 'b', 'explanation': 'c', 'kind': 'spelling'},
          ],
      ]) {
        expect(() => parse(broken(sampleReviewJson())), throwsFormatException);
      }
      expect(() => CoachReview.fromModel('text', transcript: sampleTranscript), throwsFormatException);
    });

    test('keeps at most 3 strengths, but rejects a flood', () {
      expect(parse(sampleReviewJson()..['strengths'] = List.filled(5, 'Good.')).strengths, hasLength(3));
      expect(() => parse(sampleReviewJson()..['strengths'] = List.filled(7, 'Good.')), throwsFormatException);
    });

    test('rejects text that is far too long', () {
      expect(() => parse(sampleReviewJson()..['summary'] = 'x' * 601), throwsFormatException);
    });

    test('drops corrections of words that are not in the transcript', () {
      final json = sampleReviewJson()
        ..['corrections'] = [
          {'original': 'I lead the release', 'corrected': 'I led the release', 'explanation': 'Past.', 'kind': 'grammar'},
          {'original': 'I managed ten people', 'corrected': 'I led ten people', 'explanation': 'x', 'kind': 'wording'},
        ];
      expect(parse(json).corrections.map((c) => c.original), ['I lead the release']);
    });

    test('matches the transcript across accents, case and punctuation', () {
      final json = sampleReviewJson()
        ..['corrections'] = [
          {'original': "Dans l'équipe,", 'corrected': "Au sein de l'équipe", 'explanation': 'x', 'kind': 'wording'},
        ];
      expect(parse(json, transcript: "dans l'equipe je code").corrections, hasLength(1));
    });

    test('drops corrections that change nothing', () {
      final json = sampleReviewJson()
        ..['corrections'] = [
          {'original': 'I lead the release', 'corrected': 'I lead the release.', 'explanation': 'x', 'kind': 'grammar'},
        ];
      expect(parse(json).corrections, isEmpty);
    });
  });

  test('a saved review reads back the same', () {
    final review = parse(sampleReviewJson());
    final copy = CoachReview.fromJson(jsonDecode(jsonEncode(review.toJson())) as Map<String, Object?>);
    expect(copy.toJson(), review.toJson());
  });

  group('CoachPrompt', () {
    test('asks for feedback in the language of the question', () {
      expect(CoachPrompt.systemInstruction(behaviouralQuestion.language), contains('in English'));
      final fr = CoachPrompt.systemInstruction(frenchHrQuestion.language);
      expect(fr, contains('French (France)'));
      expect(fr, contains('"vous"'));
    });

    test('sends the question, its intent and the transcript as data', () {
      final content = jsonDecode(
        CoachPrompt.userContent(const CoachRequest(question: behaviouralQuestion, transcript: '  my answer  ')),
      ) as Map<String, Object?>;
      expect(content['question'], behaviouralQuestion.text);
      expect(content['whatTheInterviewerTests'], 'Ownership and results.');
      expect(content['starWanted'], isTrue);
      expect(content['transcript'], 'my answer');
    });

    test('cuts very long transcripts', () {
      final content = CoachPrompt.userContent(CoachRequest(question: frenchHrQuestion, transcript: 'a' * 10000));
      expect((jsonDecode(content) as Map)['transcript'], hasLength(CoachPrompt.maxTranscriptChars));
    });

    test('the schema asks for STAR only for behavioural questions', () {
      final withStar = CoachPrompt.responseSchema(withStar: true);
      final without = CoachPrompt.responseSchema(withStar: false);
      expect((withStar['properties'] as Map).containsKey('star'), isTrue);
      expect(withStar['required'], contains('star'));
      expect((without['properties'] as Map).containsKey('star'), isFalse);
      expect(without['required'], isNot(contains('star')));
    });

    test('every field the schema requires is one the app reads', () {
      final required = CoachPrompt.responseSchema(withStar: true)['required'] as List;
      expect(required.toSet(), sampleReviewJson().keys.toSet());
      // STAR is required by the schema only when asked for, so the app accepts
      // reviews without it.
      for (final field in required.where((f) => f != 'star')) {
        expect(() => parse(sampleReviewJson()..remove(field)), throwsFormatException, reason: '$field is required');
      }
    });
  });
}
