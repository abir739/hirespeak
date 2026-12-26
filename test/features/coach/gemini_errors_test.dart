import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/features/coach/logic/answer_coach.dart';
import 'package:hirespeak/features/coach/logic/gemini_answer_coach.dart';

void main() {
  ModelFailure failureOf(Exception e) => modelCallFailure(e).failure;

  test('a used-up quota moves on to the next model', () {
    expect(failureOf(QuotaExceeded('quota')), ModelFailure.quota);
  });

  test('setup problems stop the chain', () {
    expect(failureOf(InvalidApiKey('key')), ModelFailure.fatal);
    expect(failureOf(ServiceApiNotEnabled('api')), ModelFailure.fatal);
    expect(failureOf(UnsupportedUserLocation()), ModelFailure.fatal);
  });

  test('an App Check refusal stops the chain with a clear message', () {
    final fromPlugin = modelCallFailure(
      FirebaseException(plugin: 'firebase_app_check', message: 'Error returned from API. code: 403 body: App attestation failed.'),
    );
    final fromServer = modelCallFailure(ServerException('Firebase App Check token is invalid.'));
    for (final e in [fromPlugin, fromServer]) {
      expect(e.failure, ModelFailure.fatal);
      expect(e.detail, appCheckRefused);
    }
  });

  test('overload, server and network errors try the next model', () {
    expect(failureOf(ServerException('Gemini Developer API is overloaded. Please try again later.')), ModelFailure.transient);
    expect(failureOf(FirebaseAIException('Server Error [503]')), ModelFailure.transient);
    expect(failureOf(FirebaseException(plugin: 'firebase_core')), ModelFailure.transient);
    expect(failureOf(Exception('no connection')), ModelFailure.transient);
  });
}
