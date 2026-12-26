import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/core/router/app_router.dart';

void main() {
  String? go(String location, {bool firebaseReady = true, bool? completed = true}) =>
      appRedirect(location: location, firebaseReady: firebaseReady, onboardingCompleted: completed);

  group('signing in is optional', () {
    test('a signed-out user reaches the app without a sign-in screen', () {
      expect(go('/home'), isNull);
      expect(go('/practice'), isNull);
      expect(go('/profile'), isNull);
    });

    test('the sign-in screens open when asked for', () {
      expect(go('/auth/login'), isNull);
      expect(go('/auth/register'), isNull);
    });

    test('they open during onboarding too, to restore an account on a new device', () {
      expect(go('/auth/login', completed: false), isNull);
      expect(go('/auth/register', completed: false), isNull);
    });

    test('without Firebase there is no account, so they lead home', () {
      expect(go('/auth/login', firebaseReady: false), '/home');
      expect(go('/auth/register', firebaseReady: false), '/home');
    });
  });

  group('onboarding', () {
    test('comes first until it is completed', () {
      expect(go('/home', completed: false), '/onboarding');
      expect(go('/onboarding', completed: false), isNull);
    });

    test('is skipped once completed, also when the settings come from the cloud', () {
      expect(go('/onboarding'), '/home');
    });

    test('waits while the settings load', () {
      expect(go('/home', completed: null), isNull);
      expect(go('/onboarding', completed: null), isNull);
    });

    test('works the same without Firebase', () {
      expect(go('/home', firebaseReady: false, completed: false), '/onboarding');
      expect(go('/home', firebaseReady: false), isNull);
    });
  });
}
