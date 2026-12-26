import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../core/speech/speech_metrics.dart';
import '../models/job.dart';
import '../models/question.dart';
import '../models/session_result.dart';
import '../models/stored_user_question.dart';
import '../models/stored_coach_review.dart';
import '../models/user_settings.dart';

part 'app_database.g.dart';

/// Stores a list of strings as a JSON array in a text column.
class StringListConverter extends TypeConverter<List<String>, String> {
  const StringListConverter();

  @override
  List<String> fromSql(String fromDb) => (jsonDecode(fromDb) as List).cast<String>();

  @override
  String toSql(List<String> value) => jsonEncode(value);
}

/// One answered question. Rows are never edited after insertion, only
/// marked as synced, so merging devices is a simple union by id.
@DataClassName('SessionRow')
class Sessions extends Table {
  TextColumn get id => text()();
  TextColumn get questionId => text()();
  TextColumn get transcript => text()();
  TextColumn get coveredKeywords => text().map(const StringListConverter())();
  TextColumn get missingKeywords => text().map(const StringListConverter())();
  IntColumn get score => integer()();
  IntColumn get timestampMs => integer()();
  IntColumn get durationSec => integer()();

  /// [SpeechMetrics] as JSON; null for sessions from before schema 3.
  TextColumn get metrics => text().nullable()();

  /// When the session was last confirmed in the cloud; null until then.
  IntColumn get syncedAtMs => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Small JSON documents, such as the user's settings, with the time they
/// last changed.
@DataClassName('KeyValueRow')
class KeyValues extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// Questions the user imported (for example answers based on their own CV).
/// Deleting keeps a tombstone row so the deletion can sync to other devices.
@DataClassName('UserQuestionRow')
class UserQuestions extends Table {
  TextColumn get id => text()();

  /// The question as JSON; kept as-is when the question is deleted.
  TextColumn get json => text()();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  IntColumn get updatedAtMs => integer()();
  IntColumn get syncedAtMs => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Where the audio of a session is kept. Local only: recordings never leave
/// the device and are not part of sync.
@DataClassName('RecordingRow')
class Recordings extends Table {
  TextColumn get sessionId => text()();
  TextColumn get path => text()();
  IntColumn get createdAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {sessionId};
}

/// The AI coach's review of a session, as JSON. Local only for now.
@DataClassName('CoachReviewRow')
class CoachReviews extends Table {
  TextColumn get sessionId => text()();
  TextColumn get json => text()();

  /// The model that wrote the review.
  TextColumn get model => text()();
  IntColumn get createdAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {sessionId};
}

/// Job offers the user prepares for, as `Job.toJson()`. Local only for now;
/// their questions are user questions, so those sync.
@DataClassName('JobRow')
class Jobs extends Table {
  TextColumn get id => text()();
  TextColumn get json => text()();
  IntColumn get createdAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(tables: [Sessions, KeyValues, UserQuestions, Recordings, CoachReviews, Jobs])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openDefault());

  static const _settingsKey = 'settings';

  /// Device-only: never read by sync.
  static const _aiConsentKey = 'aiConsent';

  /// Device-only: what the user wrote about themselves for the AI.
  static const _aiBackgroundKey = 'aiBackground';

  static QueryExecutor _openDefault() {
    return driftDatabase(
      name: 'hirespeak',
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
      ),
    );
  }

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          if (from < 2) await m.createTable(userQuestions);
          if (from < 3) {
            await m.addColumn(sessions, sessions.metrics);
            await m.createTable(recordings);
          }
          if (from < 4) await m.createTable(coachReviews);
          if (from < 5) await m.createTable(jobs);
        },
      );

  // ---------------------------------------------------------------------------
  // Sessions

  /// All sessions, newest first, updated whenever the table changes.
  Stream<List<SessionResult>> watchSessions() {
    final query = select(sessions)..orderBy([(s) => OrderingTerm.desc(s.timestampMs)]);
    return query.map(_toSession).watch();
  }

  Future<List<SessionResult>> allSessions() {
    final query = select(sessions)..orderBy([(s) => OrderingTerm.desc(s.timestampMs)]);
    return query.map(_toSession).get();
  }

  /// Saves a session recorded on this device; it still has to be synced.
  Future<void> insertSession(SessionResult session) {
    return into(sessions).insert(_toCompanion(session));
  }

  /// Adds sessions that already exist in the cloud. Sessions this device
  /// already has are left untouched.
  Future<void> insertSyncedSessions(List<SessionResult> remote, {required int syncedAtMs}) {
    return batch((b) {
      b.insertAll(
        sessions,
        [for (final s in remote) _toCompanion(s, syncedAtMs: syncedAtMs)],
        mode: InsertMode.insertOrIgnore,
      );
    });
  }

  Future<List<SessionResult>> unsyncedSessions() {
    final query = select(sessions)..where((s) => s.syncedAtMs.isNull());
    return query.map(_toSession).get();
  }

  Future<void> markSynced(Iterable<String> ids, {required int syncedAtMs}) {
    return (update(sessions)..where((s) => s.id.isIn(ids)))
        .write(SessionsCompanion(syncedAtMs: Value(syncedAtMs)));
  }

  /// Deletes every session and its AI review.
  Future<void> deleteAllSessions() {
    return transaction(() async {
      await delete(coachReviews).go();
      await delete(sessions).go();
    });
  }

  SessionResult _toSession(SessionRow row) => SessionResult(
        sessionId: row.id,
        questionId: row.questionId,
        transcript: row.transcript,
        coveredKeywords: row.coveredKeywords,
        missingKeywords: row.missingKeywords,
        score: row.score,
        timestampMs: row.timestampMs,
        durationSec: row.durationSec,
        metrics: row.metrics == null ? null : SpeechMetrics.fromJson(_decodeJson(row.metrics!)),
      );

  SessionsCompanion _toCompanion(SessionResult s, {int? syncedAtMs}) => SessionsCompanion.insert(
        id: s.sessionId,
        questionId: s.questionId,
        transcript: s.transcript,
        coveredKeywords: s.coveredKeywords,
        missingKeywords: s.missingKeywords,
        score: s.score,
        timestampMs: s.timestampMs,
        durationSec: s.durationSec,
        metrics: Value(s.metrics == null ? null : jsonEncode(s.metrics!.toJson())),
        syncedAtMs: Value(syncedAtMs),
      );

  // ---------------------------------------------------------------------------
  // Recordings

  Future<void> saveRecording(String sessionId, String path, {required int nowMs}) {
    return into(recordings).insertOnConflictUpdate(
      RecordingsCompanion.insert(sessionId: sessionId, path: path, createdAtMs: nowMs),
    );
  }

  /// The recording of a session, or null when there is none.
  Future<String?> recordingPath(String sessionId) async {
    final query = select(recordings)..where((r) => r.sessionId.equals(sessionId));
    return (await query.getSingleOrNull())?.path;
  }

  Stream<Set<String>> watchRecordedSessionIds() {
    return select(recordings).map((r) => r.sessionId).watch().map((ids) => ids.toSet());
  }

  /// Removes all but the [keep] newest recordings and returns the paths of
  /// the removed ones, so the caller can delete the files.
  Future<List<String>> pruneRecordings({required int keep}) {
    return transaction(() async {
      final query = select(recordings)
        ..orderBy([(r) => OrderingTerm.desc(r.createdAtMs)])
        ..limit(-1, offset: keep);
      final old = await query.get();
      if (old.isEmpty) return const [];
      await (delete(recordings)..where((r) => r.sessionId.isIn(old.map((o) => o.sessionId)))).go();
      return [for (final o in old) o.path];
    });
  }

  /// Removes every recording and returns their paths.
  Future<List<String>> deleteAllRecordings() {
    return transaction(() async {
      final paths = await select(recordings).map((r) => r.path).get();
      await delete(recordings).go();
      return paths;
    });
  }

  // ---------------------------------------------------------------------------
  // Settings

  Stream<UserSettings> watchSettings() {
    final query = select(keyValues)..where((kv) => kv.key.equals(_settingsKey));
    return query.watchSingleOrNull().map(
          (row) => row == null ? UserSettings.initial : _decodeSettings(row.value),
        );
  }

  Future<TimestampedSettings?> readSettings() async {
    final query = select(keyValues)..where((kv) => kv.key.equals(_settingsKey));
    final row = await query.getSingleOrNull();
    if (row == null) return null;
    return TimestampedSettings(_decodeSettings(row.value), row.updatedAtMs);
  }

  Future<void> writeSettings(TimestampedSettings value) {
    return into(keyValues).insertOnConflictUpdate(
      KeyValuesCompanion.insert(
        key: _settingsKey,
        value: jsonEncode(value.settings.toJson()),
        updatedAtMs: value.updatedAtMs,
      ),
    );
  }

  UserSettings _decodeSettings(String raw) =>
      UserSettings.fromJson((jsonDecode(raw) as Map).cast<String, Object?>());

  // ---------------------------------------------------------------------------
  // AI coach

  Stream<StoredCoachReview?> watchCoachReview(String sessionId) {
    final query = select(coachReviews)..where((r) => r.sessionId.equals(sessionId));
    return query.watchSingleOrNull().map(
          (row) => row == null
              ? null
              : StoredCoachReview(json: _decodeJson(row.json), model: row.model, createdAtMs: row.createdAtMs),
        );
  }

  Future<void> saveCoachReview(String sessionId, StoredCoachReview review) {
    return into(coachReviews).insertOnConflictUpdate(
      CoachReviewsCompanion.insert(
        sessionId: sessionId,
        json: jsonEncode(review.json),
        model: review.model,
        createdAtMs: review.createdAtMs,
      ),
    );
  }

  /// Whether the user accepted that answers are sent to the AI service, on
  /// this device.
  Stream<bool> watchAiConsent() {
    final query = select(keyValues)..where((kv) => kv.key.equals(_aiConsentKey));
    return query.watchSingleOrNull().map((row) => row?.value == 'true');
  }

  Future<void> writeAiConsent(bool accepted, {required int nowMs}) {
    return into(keyValues).insertOnConflictUpdate(
      KeyValuesCompanion.insert(key: _aiConsentKey, value: '$accepted', updatedAtMs: nowMs),
    );
  }

  /// What the user wrote about their background for the AI, or ''.
  Stream<String> watchAiBackground() {
    final query = select(keyValues)..where((kv) => kv.key.equals(_aiBackgroundKey));
    return query.watchSingleOrNull().map((row) => row?.value ?? '');
  }

  Future<String> readAiBackground() async {
    final query = select(keyValues)..where((kv) => kv.key.equals(_aiBackgroundKey));
    return (await query.getSingleOrNull())?.value ?? '';
  }

  Future<void> writeAiBackground(String background, {required int nowMs}) {
    return into(keyValues).insertOnConflictUpdate(
      KeyValuesCompanion.insert(key: _aiBackgroundKey, value: background, updatedAtMs: nowMs),
    );
  }

  // ---------------------------------------------------------------------------
  // Jobs

  /// Newest first.
  Stream<List<Job>> watchJobs() {
    final query = select(jobs)..orderBy([(j) => OrderingTerm.desc(j.createdAtMs)]);
    return query.map((row) => Job.fromJson(_decodeJson(row.json))).watch();
  }

  /// Saves a job and its questions together.
  Future<void> saveJob(Job job, List<Question> questions, {required int nowMs}) {
    return transaction(() async {
      await into(jobs).insertOnConflictUpdate(
        JobsCompanion.insert(id: job.id, json: jsonEncode(job.toJson()), createdAtMs: job.createdAtMs),
      );
      await upsertUserQuestions(questions, nowMs: nowMs);
    });
  }

  /// Deletes a job, and its questions on every device. Past sessions stay.
  Future<void> deleteJob(String jobId, {required int nowMs}) {
    final prefix = Job.questionIdPrefix(jobId);
    return transaction(() async {
      await (delete(jobs)..where((j) => j.id.equals(jobId))).go();
      // Filtered in Dart: "_" in the prefix is a wildcard for LIKE.
      final ids = [
        for (final row in await (select(userQuestions)..where((q) => q.deleted.equals(false))).get())
          if (row.id.startsWith(prefix)) row.id,
      ];
      await (update(userQuestions)..where((q) => q.id.isIn(ids))).write(
        UserQuestionsCompanion(
          deleted: const Value(true),
          updatedAtMs: Value(nowMs),
          syncedAtMs: const Value(null),
        ),
      );
    });
  }

  // ---------------------------------------------------------------------------
  // User questions

  /// The user's questions that are not deleted, sorted by id.
  Stream<List<Question>> watchUserQuestions() {
    final query = select(userQuestions)
      ..where((q) => q.deleted.equals(false))
      ..orderBy([(q) => OrderingTerm.asc(q.id)]);
    return query.map((row) => Question.fromJson(_decodeJson(row.json))).watch();
  }

  /// Adds or replaces questions; they are synced afterwards.
  Future<void> upsertUserQuestions(List<Question> questions, {required int nowMs}) {
    return batch((b) {
      b.insertAllOnConflictUpdate(userQuestions, [
        for (final q in questions)
          UserQuestionsCompanion.insert(
            id: q.id,
            json: jsonEncode(q.toJson()),
            deleted: const Value(false),
            updatedAtMs: nowMs,
            syncedAtMs: const Value(null),
          ),
      ]);
    });
  }

  /// Marks every user question as deleted, keeping tombstones for sync.
  Future<void> deleteAllUserQuestions({required int nowMs}) {
    return (update(userQuestions)..where((q) => q.deleted.equals(false))).write(
      UserQuestionsCompanion(
        deleted: const Value(true),
        updatedAtMs: Value(nowMs),
        syncedAtMs: const Value(null),
      ),
    );
  }

  Future<List<StoredUserQuestion>> unsyncedUserQuestions() {
    final query = select(userQuestions)..where((q) => q.syncedAtMs.isNull());
    return query.map(_toStored).get();
  }

  Future<List<StoredUserQuestion>> allUserQuestionRecords() => select(userQuestions).map(_toStored).get();

  /// Marks these exact versions as synced. A question changed again since it
  /// was read keeps its newer, still unsynced version.
  Future<void> markUserQuestionsSynced(Iterable<StoredUserQuestion> versions, {required int syncedAtMs}) {
    return batch((b) {
      for (final v in versions) {
        b.update(
          userQuestions,
          UserQuestionsCompanion(syncedAtMs: Value(syncedAtMs)),
          where: (q) => q.id.equals(v.id) & q.updatedAtMs.equals(v.updatedAtMs),
        );
      }
    });
  }

  /// Stores cloud versions that are newer than the local ones.
  Future<void> applyRemoteUserQuestions(List<StoredUserQuestion> remote, {required int syncedAtMs}) {
    return transaction(() async {
      final local = {for (final r in await allUserQuestionRecords()) r.id: r};
      final newer = remote.where((r) => (local[r.id]?.updatedAtMs ?? -1) < r.updatedAtMs).toList();
      if (newer.isEmpty) return;
      await batch((b) {
        b.insertAllOnConflictUpdate(userQuestions, [
          for (final r in newer)
            UserQuestionsCompanion.insert(
              id: r.id,
              json: jsonEncode(r.json),
              deleted: Value(r.deleted),
              updatedAtMs: r.updatedAtMs,
              syncedAtMs: Value(syncedAtMs),
            ),
        ]);
      });
    });
  }

  StoredUserQuestion _toStored(UserQuestionRow row) => StoredUserQuestion(
        id: row.id,
        json: _decodeJson(row.json),
        deleted: row.deleted,
        updatedAtMs: row.updatedAtMs,
      );

  Map<String, Object?> _decodeJson(String raw) => (jsonDecode(raw) as Map).cast<String, Object?>();
}
