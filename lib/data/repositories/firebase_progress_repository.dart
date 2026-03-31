import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/session_result.dart';
import '../models/user_progress.dart';

/// Firebase-backed progress + sessions repository (scaffold).
///
/// This is not yet wired into the app's Riverpod providers; it's here so
/// we can switch local->cloud during the next milestone without reworking
/// the schema later.
class FirebaseProgressRepository {
  FirebaseProgressRepository({
    required FirebaseFirestore firestore,
  }) : _firestore = firestore;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  DocumentReference<Map<String, dynamic>> userDoc(String userId) => _users.doc(userId);

  Future<UserProgress> loadProgress({required String userId}) async {
    final doc = await userDoc(userId).get();
    if (!doc.exists) return UserProgress.initial();

    final data = doc.data();
    if (data == null) return UserProgress.initial();
    return UserProgress.fromJson(data.cast<String, Object?>());
  }

  Future<void> saveProgress({required String userId, required UserProgress progress}) async {
    await userDoc(userId).set(progress.toJson() as Map<String, Object?>, SetOptions(merge: true));
  }

  Future<List<SessionResult>> loadSessions({required String userId, int limit = 50}) async {
    final snap = await userDoc(userId).collection('sessions').orderBy('timestampMs', descending: true).limit(limit).get();
    return snap.docs
        .map((d) => SessionResult.fromJson(d.data().cast<String, Object?>()))
        .toList();
  }

  Future<void> addSession({required String userId, required SessionResult session}) async {
    await userDoc(userId).collection('sessions').doc(session.sessionId).set(session.toJson() as Map<String, Object?>);
  }

  Future<void> resetAll({required String userId}) async {
    // Scaffold: in the next step we can implement proper collection cleanup with a batched delete.
    await userDoc(userId).set(UserProgress.initial().toJson() as Map<String, Object?>, SetOptions(merge: true));
  }
}

