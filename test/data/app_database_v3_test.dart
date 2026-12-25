import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/local/app_database.dart';
import 'package:hirespeak/data/models/session_result.dart';

import '../helpers/test_data.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = memoryDatabase());
  tearDown(() => db.close());

  group('session metrics', () {
    test('are stored and read back', () async {
      await db.insertSession(session('a', metrics: sampleMetrics()));
      await db.insertSession(session('b'));

      final byId = {for (final s in await db.allSessions()) s.sessionId: s};
      final m = byId['a']!.metrics!;
      expect(m.wordCount, 150);
      expect(m.fillers, {'um': 3, 'you know': 1});
      expect(m.longPauses, 2);
      expect(m.speakingTime, const Duration(seconds: 60));
      expect(byId['b']!.metrics, isNull);
    });

    test('survive the JSON round trip used for sync', () {
      final original = session('a', metrics: sampleMetrics());
      final copy = SessionResult.fromJson(original.toJson());
      expect(copy.metrics!.toJson(), original.metrics!.toJson());
    });

    test('are left out of the JSON when absent, as older sessions expect', () {
      expect(session('a').toJson().containsKey('metrics'), isFalse);
      expect(SessionResult.fromJson(session('a').toJson()).metrics, isNull);
    });
  });

  group('recordings', () {
    test('are found by session and listed', () async {
      await db.saveRecording('s1', '/r/s1.wav', nowMs: 1);
      expect(await db.recordingPath('s1'), '/r/s1.wav');
      expect(await db.recordingPath('s2'), isNull);
      expect(await db.watchRecordedSessionIds().first, {'s1'});
    });

    test('pruning keeps the newest and returns the paths it removed', () async {
      for (var i = 1; i <= 5; i++) {
        await db.saveRecording('s$i', '/r/s$i.wav', nowMs: i);
      }

      final removed = await db.pruneRecordings(keep: 3);

      expect(removed, unorderedEquals(['/r/s1.wav', '/r/s2.wav']));
      expect(await db.watchRecordedSessionIds().first, {'s3', 's4', 's5'});
      expect(await db.pruneRecordings(keep: 3), isEmpty);
    });

    test('deleting all returns every path', () async {
      await db.saveRecording('s1', '/r/s1.wav', nowMs: 1);
      await db.saveRecording('s2', '/r/s2.wav', nowMs: 2);

      expect(await db.deleteAllRecordings(), unorderedEquals(['/r/s1.wav', '/r/s2.wav']));
      expect(await db.watchRecordedSessionIds().first, isEmpty);
    });
  });

  test('a version 2 database gains metrics and recordings and keeps its data', () async {
    final v2 = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(
          setup: (raw) {
            raw.execute('''
              CREATE TABLE sessions (
                id TEXT NOT NULL PRIMARY KEY, question_id TEXT NOT NULL,
                transcript TEXT NOT NULL, covered_keywords TEXT NOT NULL,
                missing_keywords TEXT NOT NULL, score INTEGER NOT NULL,
                timestamp_ms INTEGER NOT NULL, duration_sec INTEGER NOT NULL,
                synced_at_ms INTEGER NULL)
            ''');
            raw.execute('''
              CREATE TABLE key_values (
                key TEXT NOT NULL PRIMARY KEY, value TEXT NOT NULL,
                updated_at_ms INTEGER NOT NULL)
            ''');
            raw.execute('''
              CREATE TABLE user_questions (
                id TEXT NOT NULL PRIMARY KEY, json TEXT NOT NULL,
                deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
                updated_at_ms INTEGER NOT NULL, synced_at_ms INTEGER NULL)
            ''');
            raw.execute(
              "INSERT INTO sessions VALUES ('old', 'en_hr_about_you', 't', '[]', '[]', 50, 1, 60, 5)",
            );
            raw.execute('PRAGMA user_version = 2');
          },
        ),
        closeStreamsSynchronously: true,
      ),
    );
    addTearDown(v2.close);

    final old = (await v2.allSessions()).single;
    expect(old.sessionId, 'old');
    expect(old.metrics, isNull);
    expect(await v2.unsyncedSessions(), isEmpty);

    await v2.insertSession(session('new', metrics: sampleMetrics()));
    await v2.saveRecording('new', '/r/new.wav', nowMs: 1);
    expect((await v2.allSessions()).firstWhere((s) => s.sessionId == 'new').metrics, isNotNull);
    expect(await v2.recordingPath('new'), '/r/new.wav');
  });
}
