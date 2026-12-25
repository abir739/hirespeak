import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../models/session_result.dart';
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

@DriftDatabase(tables: [Sessions, KeyValues])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openDefault());

  static const _settingsKey = 'settings';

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
  int get schemaVersion => 1;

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

  Future<void> deleteAllSessions() => delete(sessions).go();

  SessionResult _toSession(SessionRow row) => SessionResult(
        sessionId: row.id,
        questionId: row.questionId,
        transcript: row.transcript,
        coveredKeywords: row.coveredKeywords,
        missingKeywords: row.missingKeywords,
        score: row.score,
        timestampMs: row.timestampMs,
        durationSec: row.durationSec,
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
        syncedAtMs: Value(syncedAtMs),
      );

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
}
