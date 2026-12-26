import '../../coach/logic/answer_coach.dart';
import '../../coach/logic/gemini_answer_coach.dart';
import 'job_prompt.dart';
import 'job_question_set.dart';

/// Makes interview questions for a job offer with an AI model.
abstract interface class JobMaker {
  /// Returns the checked questions and the model that wrote them. Throws a
  /// [CoachException] when no usable set can be made.
  Future<(JobQuestionSet, String)> make(JobRequest request);
}

class ModelChainJobMaker implements JobMaker {
  ModelChainJobMaker(this._chain);

  final ModelChain _chain;

  @override
  Future<(JobQuestionSet, String)> make(JobRequest request) {
    return _chain.run(
      systemInstruction: JobPrompt.systemInstruction(request.language),
      userContent: JobPrompt.userContent(request),
      schema: JobPrompt.responseSchema(),
      parse: JobQuestionSet.fromModel,
    );
  }
}

/// The job maker on Gemini, with the coach's models. A set of questions
/// with answers takes longer to write than a review.
JobMaker geminiJobMaker() => ModelChainJobMaker(
      ModelChain(models: coachModelList, generate: geminiGenerate(), timeout: const Duration(seconds: 90)),
    );
