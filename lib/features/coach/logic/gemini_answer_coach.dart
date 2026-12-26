import 'package:firebase_ai/firebase_ai.dart';

import 'answer_coach.dart';

/// Models tried in order. The `-latest` aliases follow Google's newest
/// release, so the app keeps working when a model version is retired.
/// Flash-Lite comes first because its free daily quota is the largest.
///
/// Override with `--dart-define=COACH_MODELS=model-a,model-b`.
const coachModels = String.fromEnvironment('COACH_MODELS', defaultValue: 'gemini-flash-lite-latest,gemini-flash-latest');

/// The coach on the Gemini Developer API through Firebase AI Logic, which
/// works on the free Spark plan: no API key in the app, no billing account.
AnswerCoach geminiAnswerCoach() {
  final ai = FirebaseAI.googleAI();
  return ModelChainCoach(
    models: coachModels.split(',').map((m) => m.trim()).where((m) => m.isNotEmpty).toList(),
    generate: ({required model, required systemInstruction, required userContent, required schema}) async {
      final generative = ai.generativeModel(
        model: model,
        systemInstruction: Content.system(systemInstruction),
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
          responseJsonSchema: schema,
          temperature: 0.3,
        ),
      );
      try {
        final response = await generative.generateContent([Content.text(userContent)]);
        return response.text;
      } on QuotaExceeded catch (e) {
        throw ModelCallException(ModelFailure.quota, e.message);
      } on InvalidApiKey catch (e) {
        throw ModelCallException(ModelFailure.fatal, e.message);
      } on ServiceApiNotEnabled catch (e) {
        throw ModelCallException(ModelFailure.fatal, e.message);
      } on UnsupportedUserLocation catch (e) {
        throw ModelCallException(ModelFailure.fatal, e.message);
      } on FirebaseAIException catch (e) {
        // Server errors, overload, or a model name that no longer exists.
        throw ModelCallException(ModelFailure.transient, e.message);
      } on Exception catch (e) {
        // SDK errors and network errors, such as no connection.
        throw ModelCallException(ModelFailure.transient, e.toString());
      }
    },
  );
}
