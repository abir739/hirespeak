import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_init.dart';

final firebaseReadyProvider = Provider<bool>((ref) {
  return FirebaseInit.initialized;
});

final authUidProvider = Provider<String?>((ref) {
  if (!FirebaseInit.initialized) return null;
  return FirebaseAuth.instance.currentUser?.uid;
});

final authUserStreamProvider = StreamProvider<User?>((ref) {
  if (!FirebaseInit.initialized) {
    return Stream<User?>.value(null);
  }
  return FirebaseAuth.instance.authStateChanges();
});

