import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/features/coach/logic/answer_coach.dart';
import 'package:hirespeak/features/coach/logic/coach_prompt.dart';

import 'coach_samples.dart';

/// A scripted model: each call takes the next reply for that model, which is
/// either JSON text or a [ModelFailure] to throw.
class ScriptedModels {
  ScriptedModels(this.replies);

  final Map<String, List<Object>> replies;
  final calls = <String>[];
  Map<String, Object?>? lastSchema;

  Future<String?> call({
    required String model,
    required String systemInstruction,
    required String userContent,
    required Map<String, Object?> schema,
  }) async {
    calls.add(model);
    lastSchema = schema;
    final reply = replies[model]!.removeAt(0);
    if (reply is ModelFailure) throw ModelCallException(reply);
    if (reply == #hang) return Completer<String?>().future;
    return reply as String;
  }
}

void main() {
  final valid = jsonEncode(sampleReviewJson());
  const request = CoachRequest(question: behaviouralQuestion, transcript: sampleTranscript);

  ModelChainCoach coach(ScriptedModels models) => ModelChainCoach(
        models: const ['lite', 'flash'],
        generate: models.call,
        timeout: const Duration(milliseconds: 50),
      );

  test('the first model answers', () async {
    final models = ScriptedModels({
      'lite': [valid],
    });
    final result = await coach(models).review(request);
    expect(result.model, 'lite');
    expect(result.review.star, isNotNull);
    expect(models.calls, ['lite']);
    expect((models.lastSchema!['properties'] as Map).containsKey('star'), isTrue);
  });

  test('when a model has no quota left, the next one is tried', () async {
    final models = ScriptedModels({
      'lite': [ModelFailure.quota],
      'flash': [valid],
    });
    expect((await coach(models).review(request)).model, 'flash');
  });

  test('when every quota is used up, the user is told so', () async {
    final models = ScriptedModels({
      'lite': [ModelFailure.quota],
      'flash': [ModelFailure.quota],
    });
    await expectLater(coach(models).review(request), throwsA(isA<CoachQuotaExceeded>()));
  });

  test('an invalid answer gets one more try with the same model', () async {
    final models = ScriptedModels({
      'lite': ['{"summary": "no other fields"}', valid],
    });
    expect((await coach(models).review(request)).model, 'lite');
    expect(models.calls, ['lite', 'lite']);
  });

  test('never a valid answer: a clear error, after every model was tried twice', () async {
    final models = ScriptedModels({
      'lite': ['not json', '{}'],
      'flash': ['[]', '{"summary": ""}'],
    });
    await expectLater(coach(models).review(request), throwsA(isA<CoachBadAnswer>()));
    expect(models.calls, ['lite', 'lite', 'flash', 'flash']);
  });

  test('a setup problem stops at once: another model would not fix it', () async {
    final models = ScriptedModels({
      'lite': [ModelFailure.fatal],
      'flash': [valid],
    });
    await expectLater(coach(models).review(request), throwsA(isA<CoachUnavailable>()));
    expect(models.calls, ['lite']);
  });

  test('outages and timeouts move to the next model, then report unavailable', () async {
    final recovered = ScriptedModels({
      'lite': [#hang],
      'flash': [valid],
    });
    expect((await coach(recovered).review(request)).model, 'flash');

    final down = ScriptedModels({
      'lite': [ModelFailure.transient],
      'flash': [#hang],
    });
    await expectLater(coach(down).review(request), throwsA(isA<CoachUnavailable>()));
  });

  test('STAR is not asked for questions that are not behavioural', () async {
    final models = ScriptedModels({
      'lite': [jsonEncode(sampleReviewJson(withStar: false))],
    });
    final result = await coach(models)
        .review(const CoachRequest(question: frenchHrQuestion, transcript: 'Je suis développeuse mobile.'));
    expect(result.review.star, isNull);
    expect((models.lastSchema!['properties'] as Map).containsKey('star'), isFalse);
  });
}
