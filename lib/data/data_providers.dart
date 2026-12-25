import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/firebase/auth_providers.dart';
import '../core/services/firebase/firestore_instance.dart';
import '../core/speech/recording_files.dart';
import 'local/app_database.dart';
import 'models/session_result.dart';
import 'questions/personal_questions.dart';
import 'models/user_settings.dart';
import 'remote/firestore_remote_store.dart';
import 'remote/remote_store.dart';
import 'sync/sync_service.dart';

/// The on-device database: the source of truth for everything the UI shows.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// The cloud copy, or null when Firebase is not configured.
final remoteStoreProvider = Provider<RemoteStore?>((ref) {
  if (!ref.watch(firebaseReadyProvider)) return null;
  return FirestoreRemoteStore(ref.watch(firestoreInstanceProvider));
});

final currentUidProvider = Provider<String?>((ref) {
  return ref.watch(authUserStreamProvider).value?.uid;
});

/// All sessions, newest first.
final sessionsProvider = StreamProvider<List<SessionResult>>((ref) {
  return ref.watch(appDatabaseProvider).watchSessions();
});

/// Recordings of the current browser tab. On the web a recording is a blob
/// URL that dies with the page, so it is kept in memory, never in the DB.
final transientRecordingsProvider = NotifierProvider<TransientRecordings, Map<String, String>>(TransientRecordings.new);

class TransientRecordings extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() => const {};

  void add(String sessionId, String path) => state = {...state, sessionId: path};

  void clear() => state = const {};
}

/// The audio of a session, if it is still available on this device.
final recordingPathProvider = FutureProvider.family<String?, String>((ref, sessionId) async {
  final transient = ref.watch(transientRecordingsProvider)[sessionId];
  if (transient != null) return transient;
  ref.watch(recordedSessionIdsProvider);
  final path = await ref.watch(appDatabaseProvider).recordingPath(sessionId);
  if (path == null || !await RecordingFiles.exists(path)) return null;
  return path;
});

final recordedSessionIdsProvider = StreamProvider<Set<String>>((ref) {
  return ref.watch(appDatabaseProvider).watchRecordedSessionIds();
});

final settingsProvider = StreamProvider<UserSettings>((ref) {
  return ref.watch(appDatabaseProvider).watchSettings();
});

// -----------------------------------------------------------------------------
// Sync

enum SyncStatus { offline, idle, syncing, error }

class SyncState {
  const SyncState(this.status, {this.lastSyncedAt, this.error});

  final SyncStatus status;
  final DateTime? lastSyncedAt;
  final String? error;
}

/// Syncs when the user signs in and after every local change. Without a
/// signed-in user, data simply stays on the device.
final syncControllerProvider = NotifierProvider<SyncController, SyncState>(SyncController.new);

class SyncController extends Notifier<SyncState> {
  bool _syncAgain = false;

  SyncService? get _service {
    final remote = ref.read(remoteStoreProvider);
    if (remote == null) return null;
    return SyncService(local: ref.read(appDatabaseProvider), remote: remote);
  }

  @override
  SyncState build() {
    final uid = ref.watch(currentUidProvider);
    final remote = ref.watch(remoteStoreProvider);
    if (uid == null || remote == null) return const SyncState(SyncStatus.offline);

    scheduleMicrotask(sync);
    return const SyncState(SyncStatus.idle);
  }

  Future<void> sync() async {
    final uid = ref.read(currentUidProvider);
    final service = _service;
    if (uid == null || service == null) return;

    // A change made while syncing is picked up by one extra pass.
    if (state.status == SyncStatus.syncing) {
      _syncAgain = true;
      return;
    }

    state = SyncState(SyncStatus.syncing, lastSyncedAt: state.lastSyncedAt);
    try {
      await service.sync(uid);
      state = SyncState(SyncStatus.idle, lastSyncedAt: DateTime.now());
    } catch (e) {
      debugPrint('Sync failed: $e');
      state = SyncState(SyncStatus.error, lastSyncedAt: state.lastSyncedAt, error: e.toString());
    }

    if (_syncAgain) {
      _syncAgain = false;
      await sync();
    }
  }
}

// -----------------------------------------------------------------------------
// Writes

final sessionActionsProvider = Provider<SessionActions>(SessionActions.new);

class SessionActions {
  SessionActions(this._ref);

  final Ref _ref;

  /// How many recordings are kept on the device; older ones are deleted.
  /// A two-minute answer is about 4 MB, so this stays around 120 MB.
  static const keptRecordings = 30;

  /// Saves a session and, when given, its audio. Audio stays on the device.
  Future<void> record(SessionResult session, {String? audioPath}) async {
    final db = _ref.read(appDatabaseProvider);
    await db.insertSession(session);
    unawaited(_ref.read(syncControllerProvider.notifier).sync());

    if (audioPath == null) return;
    if (!RecordingFiles.persistent) {
      _ref.read(transientRecordingsProvider.notifier).add(session.sessionId, audioPath);
      return;
    }
    await db.saveRecording(session.sessionId, audioPath, nowMs: DateTime.now().millisecondsSinceEpoch);
    for (final old in await db.pruneRecordings(keep: keptRecordings)) {
      await RecordingFiles.delete(old);
    }
  }

  /// Deletes every session and recording, sessions also from the cloud
  /// when signed in.
  Future<void> deleteAll() async {
    final db = _ref.read(appDatabaseProvider);
    for (final path in await db.deleteAllRecordings()) {
      await RecordingFiles.delete(path);
    }
    _ref.read(transientRecordingsProvider.notifier).clear();

    final uid = _ref.read(currentUidProvider);
    final remote = _ref.read(remoteStoreProvider);
    if (uid != null && remote != null) {
      await SyncService(local: db, remote: remote).deleteAllSessions(uid);
    } else {
      await db.deleteAllSessions();
    }
  }
}

final settingsActionsProvider = Provider<SettingsActions>(SettingsActions.new);

class SettingsActions {
  SettingsActions(this._ref);

  final Ref _ref;

  Future<void> update(UserSettings Function(UserSettings current) change) async {
    final db = _ref.read(appDatabaseProvider);
    final current = (await db.readSettings())?.settings ?? UserSettings.initial;
    await db.writeSettings(
      TimestampedSettings(change(current), DateTime.now().millisecondsSinceEpoch),
    );
    unawaited(_ref.read(syncControllerProvider.notifier).sync());
  }
}

final userQuestionActionsProvider = Provider<UserQuestionActions>(UserQuestionActions.new);

class UserQuestionActions {
  UserQuestionActions(this._ref);

  final Ref _ref;

  /// Imports questions from a JSON file's content and returns how many were
  /// added or replaced. Throws [FormatException] for invalid files.
  Future<int> importFrom(String document) async {
    final questions = PersonalQuestions.parse(document);
    await _ref
        .read(appDatabaseProvider)
        .upsertUserQuestions(questions, nowMs: DateTime.now().millisecondsSinceEpoch);
    unawaited(_ref.read(syncControllerProvider.notifier).sync());
    return questions.length;
  }

  /// Deletes all the user's questions on every device. Their past sessions
  /// are kept.
  Future<void> deleteAll() async {
    await _ref.read(appDatabaseProvider).deleteAllUserQuestions(nowMs: DateTime.now().millisecondsSinceEpoch);
    unawaited(_ref.read(syncControllerProvider.notifier).sync());
  }
}
