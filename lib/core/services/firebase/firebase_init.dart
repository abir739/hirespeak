import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// A debug secret registered in the Firebase console (App Check > Apps >
/// Manage debug tokens). Firebase AI Logic only accepts calls with a valid
/// App Check token. The production provider (Play Integrity) needs a paid
/// Play Console account, so this app allows its owner's own devices instead.
///
/// Pass it at build time from a file that stays out of git:
/// `flutter run --dart-define-from-file=app_check.local.json`.
/// Builds without it work fully, except for the AI coach.
const appCheckDebugToken = String.fromEnvironment('APP_CHECK_DEBUG_TOKEN');

/// Best-effort Firebase initialization.
///
/// During early prototyping you might not have `google-services.json` /
/// platform config files yet. In that case we keep the app functional by
/// falling back to local storage.
class FirebaseInit {
  FirebaseInit._();

  static bool initialized = false;

  /// Whether calls to Firebase AI Logic carry an App Check token.
  static bool appCheckActive = false;

  static Future<void> init() async {
    try {
      await Firebase.initializeApp();
      initialized = true;
    } catch (e) {
      initialized = false;
      debugPrint('Firebase init skipped: $e');
      return;
    }
    if (appCheckDebugToken.isEmpty || kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await FirebaseAppCheck.instance.activate(
        providerAndroid: const AndroidDebugProvider(debugToken: appCheckDebugToken),
      );
      appCheckActive = true;
    } catch (e) {
      debugPrint('App Check not activated: $e');
    }
  }
}
