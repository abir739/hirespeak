import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/session_result.dart';
import '../models/stored_user_question.dart';
import '../models/user_settings.dart';
import 'remote_store.dart';

/// Firestore layout (see firestore.rules):
///
///   users/{uid}                    { settings: {...}, settingsUpdatedAtMs }
///   users/{uid}/sessions/{id}      one SessionResult per document
///   users/{uid}/questions/{id}     { question, deleted, updatedAtMs }
class FirestoreRemoteStore implements RemoteStore {
  FirestoreRemoteStore(this._firestore);

  /// Firestore allows at most 500 writes per batch.
  static const _batchLimit = 500;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _user(String uid) => _firestore.collection('users').doc(uid);

  CollectionReference<Map<String, dynamic>> _sessions(String uid) => _user(uid).collection('sessions');

  CollectionReference<Map<String, dynamic>> _questions(String uid) => _user(uid).collection('questions');

  @override
  Future<List<SessionResult>> fetchSessions(String uid) async {
    final snapshot = await _sessions(uid).get();
    return [
      for (final doc in snapshot.docs) SessionResult.fromJson(doc.data().cast<String, Object?>()),
    ];
  }

  @override
  Future<void> upsertSessions(String uid, List<SessionResult> sessions) async {
    for (var start = 0; start < sessions.length; start += _batchLimit) {
      final batch = _firestore.batch();
      for (final session in sessions.skip(start).take(_batchLimit)) {
        batch.set(_sessions(uid).doc(session.sessionId), session.toJson());
      }
      await batch.commit();
    }
  }

  @override
  Future<void> deleteAllSessions(String uid) async {
    while (true) {
      final snapshot = await _sessions(uid).limit(_batchLimit).get();
      if (snapshot.docs.isEmpty) return;
      final batch = _firestore.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }

  @override
  Future<TimestampedSettings?> fetchSettings(String uid) async {
    final data = (await _user(uid).get()).data();
    final settings = data?['settings'];
    final updatedAtMs = data?['settingsUpdatedAtMs'];
    if (settings is! Map || updatedAtMs is! num) return null;
    return TimestampedSettings(
      UserSettings.fromJson(settings.cast<String, Object?>()),
      updatedAtMs.round(),
    );
  }

  @override
  Future<void> saveSettings(String uid, TimestampedSettings settings) {
    return _user(uid).set(
      {
        'settings': settings.settings.toJson(),
        'settingsUpdatedAtMs': settings.updatedAtMs,
      },
      SetOptions(merge: true),
    );
  }

  @override
  Future<List<StoredUserQuestion>> fetchUserQuestions(String uid) async {
    final snapshot = await _questions(uid).get();
    return [
      for (final doc in snapshot.docs)
        StoredUserQuestion(
          id: doc.id,
          json: (doc.data()['question'] as Map).cast<String, Object?>(),
          deleted: doc.data()['deleted'] == true,
          updatedAtMs: (doc.data()['updatedAtMs'] as num).round(),
        ),
    ];
  }

  @override
  Future<void> upsertUserQuestions(String uid, List<StoredUserQuestion> questions) async {
    for (var start = 0; start < questions.length; start += _batchLimit) {
      final batch = _firestore.batch();
      for (final q in questions.skip(start).take(_batchLimit)) {
        batch.set(_questions(uid).doc(q.id), {
          'question': q.json,
          'deleted': q.deleted,
          'updatedAtMs': q.updatedAtMs,
        });
      }
      await batch.commit();
    }
  }
}
