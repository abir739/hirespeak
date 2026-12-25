import '../local/app_database.dart';
import '../remote/remote_store.dart';

/// Two-way sync between the local database and the user's cloud copy.
///
/// - Sessions are append-only, so sync is a union by id: unsynced local
///   sessions are pushed, and remote sessions this device lacks are pulled.
/// - Settings and user questions use last-write-wins on `updatedAtMs`;
///   deleted questions are kept as tombstones so deletions sync too.
///
/// Every step is idempotent, so a sync interrupted by a lost connection is
/// simply finished by the next one.
class SyncService {
  SyncService({
    required AppDatabase local,
    required RemoteStore remote,
    DateTime Function()? clock,
  })  : _local = local,
        _remote = remote,
        _clock = clock ?? DateTime.now;

  final AppDatabase _local;
  final RemoteStore _remote;
  final DateTime Function() _clock;

  Future<void> sync(String uid) async {
    await _syncSessions(uid);
    await _syncSettings(uid);
    await _syncUserQuestions(uid);
  }

  /// Deletes every session on this device and in the cloud.
  Future<void> deleteAllSessions(String uid) async {
    await _remote.deleteAllSessions(uid);
    await _local.deleteAllSessions();
  }

  Future<void> _syncSessions(String uid) async {
    final pending = await _local.unsyncedSessions();
    if (pending.isNotEmpty) {
      await _remote.upsertSessions(uid, pending);
      await _local.markSynced(pending.map((s) => s.sessionId), syncedAtMs: _now());
    }

    final remote = await _remote.fetchSessions(uid);
    if (remote.isNotEmpty) {
      await _local.insertSyncedSessions(remote, syncedAtMs: _now());
    }
  }

  Future<void> _syncSettings(String uid) async {
    final local = await _local.readSettings();
    final remote = await _remote.fetchSettings(uid);

    if (local == null && remote == null) return;
    if (remote == null || (local != null && local.updatedAtMs > remote.updatedAtMs)) {
      await _remote.saveSettings(uid, local!);
    } else if (local == null || remote.updatedAtMs > local.updatedAtMs) {
      await _local.writeSettings(remote);
    }
  }

  Future<void> _syncUserQuestions(String uid) async {
    final remote = await _remote.fetchUserQuestions(uid);
    final remoteUpdatedAt = {for (final r in remote) r.id: r.updatedAtMs};

    // Push local changes unless the cloud already has a newer version.
    final pending = await _local.unsyncedUserQuestions();
    final toPush = pending.where((q) => (remoteUpdatedAt[q.id] ?? -1) < q.updatedAtMs).toList();
    if (toPush.isNotEmpty) await _remote.upsertUserQuestions(uid, toPush);

    await _local.applyRemoteUserQuestions(remote, syncedAtMs: _now());
    await _local.markUserQuestionsSynced(pending, syncedAtMs: _now());
  }

  int _now() => _clock().millisecondsSinceEpoch;
}
