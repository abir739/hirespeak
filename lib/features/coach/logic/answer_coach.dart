import 'dart:async';
import 'dart:convert';

import 'coach_prompt.dart';
import 'coach_review.dart';

/// Reviews an answer with an AI model.
abstract interface class AnswerCoach {
  /// Throws a [CoachException] when no review can be made.
  Future<CoachResult> review(CoachRequest request);
}

class CoachResult {
  const CoachResult(this.review, {required this.model});

  final CoachReview review;

  /// The model that wrote the review.
  final String model;
}

/// Why the coach could not review an answer, in words for the user.
sealed class CoachException implements Exception {
  const CoachException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Every model's free daily quota is used up.
final class CoachQuotaExceeded extends CoachException {
  const CoachQuotaExceeded()
      : super('The free AI limit for today is used up. It resets every day; '
            'the score and delivery feedback above still work.');
}

/// The AI service can't be reached or isn't set up.
final class CoachUnavailable extends CoachException {
  const CoachUnavailable([super.message = 'The AI coach is not available right now. Please try again later.']);
}

/// The models answered, but never with a valid review.
final class CoachBadAnswer extends CoachException {
  const CoachBadAnswer() : super('The AI gave an answer the app could not use. Please try again.');
}

/// What a single model call can fail with, as reported by a [GenerateJson].
enum ModelFailure {
  /// This model's quota is used up; another model may still have some.
  quota,

  /// A temporary problem with this model (server error, timeout, overload).
  transient,

  /// A problem no other model will fix (invalid key, API not enabled).
  fatal,
}

class ModelCallException implements Exception {
  const ModelCallException(this.failure, [this.detail = '']);

  final ModelFailure failure;
  final String detail;

  @override
  String toString() => 'ModelCallException(${failure.name}): $detail';
}

/// Asks [model] for JSON that follows [schema]; returns the raw text.
/// Throws [ModelCallException] on failure.
typedef GenerateJson = Future<String?> Function({
  required String model,
  required String systemInstruction,
  required String userContent,
  required Map<String, Object?> schema,
});

/// Tries [models] in order until one returns a valid review.
///
/// A model is skipped when its quota is used up or it fails for a temporary
/// reason; a model whose answer doesn't validate gets one more try first.
class ModelChainCoach implements AnswerCoach {
  ModelChainCoach({required this.models, required this.generate, this.timeout = const Duration(seconds: 45)})
      : assert(models.isNotEmpty);

  final List<String> models;
  final GenerateJson generate;
  final Duration timeout;

  @override
  Future<CoachResult> review(CoachRequest request) async {
    final system = CoachPrompt.systemInstruction(request.question.language);
    final user = CoachPrompt.userContent(request);
    final schema = CoachPrompt.responseSchema(withStar: request.wantsStar);

    var sawBadAnswer = false;
    var sawOutage = false;
    for (final model in models) {
      for (var attempt = 0; attempt < 2; attempt++) {
        try {
          final text = await generate(model: model, systemInstruction: system, userContent: user, schema: schema)
              .timeout(timeout);
          final review = CoachReview.fromModel(jsonDecode(text ?? ''), transcript: request.transcript);
          return CoachResult(review, model: model);
        } on FormatException {
          sawBadAnswer = true;
          continue; // one more try with the same model
        } on TimeoutException {
          sawOutage = true;
        } on ModelCallException catch (e) {
          if (e.failure == ModelFailure.fatal) {
            throw CoachUnavailable(
              'The AI coach is not set up correctly. Check that the Gemini Developer API is enabled '
              'for Firebase AI Logic. ${e.detail}'.trim(),
            );
          }
          if (e.failure == ModelFailure.transient) sawOutage = true;
        }
        break; // quota, outage or timeout: next model
      }
    }
    if (sawBadAnswer) throw const CoachBadAnswer();
    if (sawOutage) throw const CoachUnavailable();
    throw const CoachQuotaExceeded();
  }
}
