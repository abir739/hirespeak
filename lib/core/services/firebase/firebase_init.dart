import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Best-effort Firebase initialization.
///
/// During early prototyping you might not have `google-services.json` /
/// platform config files yet. In that case we keep the app functional by
/// falling back to local storage.
class FirebaseInit {
  FirebaseInit._();

  static bool initialized = false;

  static Future<void> init() async {
    try {
      await Firebase.initializeApp();
      initialized = true;
    } catch (e) {
      initialized = false;
      debugPrint('Firebase init skipped: $e');
    }
  }
}

