import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'answer_coach.dart';

/// Models tried in order. The `-latest` aliases follow Google's newest
/// release, so the app keeps working when a model version is retired.
/// Flash-Lite comes first because its free daily quota is the largest.
///
/// Override with `--dart-define=COACH_MODELS=model-a,model-b`.
const coachModels = String.fromEnvironment('COACH_MODELS', defaultValue: 'gemini-flash-lite-latest,gemini-flash-latest');

/// Calls to the Gemini Developer API through Firebase AI Logic, which works
/// on the free Spark plan: no API key in the app, no billing account. Every
/// call carries an App Check token once App Check is activated (see
/// `appCheckDebugToken`).
GenerateJson geminiGenerate() {
  final ai = FirebaseAI.googleAI();
  return ({required model, required systemInstruction, required userContent, required schema}) async {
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
    } on Exception catch (e) {
      throw modelCallFailure(e);
    }
  };
}

/// [coachModels], split.
List<String> get coachModelList => coachModels.split(',').map((m) => m.trim()).where((m) => m.isNotEmpty).toList();

/// The coach on Gemini.
AnswerCoach geminiAnswerCoach() => ModelChainCoach(models: coachModelList, generate: geminiGenerate());

/// How a failed Gemini call should be handled by [ModelChainCoach].
@visibleForTesting
ModelCallException modelCallFailure(Exception e) => switch (e) {
      QuotaExceeded() => ModelCallException(ModelFailure.quota, e.message),
      InvalidApiKey() || ServiceApiNotEnabled() || UnsupportedUserLocation() =>
        ModelCallException(ModelFailure.fatal, (e as FirebaseAIException).message),
      // App Check refused this device: its debug token isn't registered.
      FirebaseException(plugin: 'firebase_app_check') => const ModelCallException(ModelFailure.fatal, appCheckRefused),
      FirebaseAIException(:final message) when message.contains('App Check') =>
        const ModelCallException(ModelFailure.fatal, appCheckRefused),
      // Server errors, overload, or a model name that no longer exists.
      FirebaseAIException(:final message) => ModelCallException(ModelFailure.transient, message),
      // SDK and network errors, such as no connection.
      _ => ModelCallException(ModelFailure.transient, e.toString()),
    };

const appCheckRefused = 'App Check did not accept this device. '
    'Register its debug token in the Firebase console (App Check > Apps > Manage debug tokens).';
