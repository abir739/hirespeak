import '../models/session_result.dart';
import '../models/stored_user_question.dart';
import '../models/user_settings.dart';

/// Cloud copy of one user's data. Implemented with Firestore in the app and
/// with an in-memory fake in tests.
abstract interface class RemoteStore {
  Future<List<SessionResult>> fetchSessions(String uid);

  /// Writes sessions; writing an existing id again overwrites it with the
  /// same content, so retries are safe.
  Future<void> upsertSessions(String uid, List<SessionResult> sessions);

  Future<void> deleteAllSessions(String uid);

  Future<TimestampedSettings?> fetchSettings(String uid);

  Future<void> saveSettings(String uid, TimestampedSettings settings);

  /// All of the user's questions, including deleted ones (tombstones).
  Future<List<StoredUserQuestion>> fetchUserQuestions(String uid);

  Future<void> upsertUserQuestions(String uid, List<StoredUserQuestion> questions);
}
