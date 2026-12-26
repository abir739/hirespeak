import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/local/app_database.dart';
import 'package:hirespeak/data/models/stored_coach_review.dart';

import '../helpers/test_data.dart';

const review = StoredCoachReview(json: {'summary': 'Good.'}, model: 'lite', createdAtMs: 5);

void main() {
  late AppDatabase db;

  setUp(() => db = memoryDatabase());
  tearDown(() => db.close());

  test('a coach review is saved per session and read back', () async {
    expect(await db.watchCoachReview('s1').first, isNull);

    await db.saveCoachReview('s1', review);
    final stored = (await db.watchCoachReview('s1').first)!;
    expect(stored.json, {'summary': 'Good.'});
    expect(stored.model, 'lite');
    expect(stored.createdAtMs, 5);
    expect(await db.watchCoachReview('s2').first, isNull);
  });

  test('a new review of the same session replaces the old one', () async {
    await db.saveCoachReview('s1', review);
    await db.saveCoachReview('s1', const StoredCoachReview(json: {'summary': 'Better.'}, model: 'flash', createdAtMs: 6));
    expect((await db.watchCoachReview('s1').first)!.model, 'flash');
  });

  test('deleting the history deletes the reviews too', () async {
    await db.insertSession(session('s1'));
    await db.saveCoachReview('s1', review);

    await db.deleteAllSessions();

    expect(await db.allSessions(), isEmpty);
    expect(await db.watchCoachReview('s1').first, isNull);
  });

  test('AI consent is off until accepted, and is not part of the settings', () async {
    expect(await db.watchAiConsent().first, isFalse);
    await db.writeAiConsent(true, nowMs: 1);
    expect(await db.watchAiConsent().first, isTrue);
    expect(await db.readSettings(), isNull);
  });

  test('a version 3 database gains the reviews table and keeps its data', () async {
    final v3 = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(
          setup: (raw) {
            raw.execute('''
              CREATE TABLE sessions (
                id TEXT NOT NULL PRIMARY KEY, question_id TEXT NOT NULL,
                transcript TEXT NOT NULL, covered_keywords TEXT NOT NULL,
                missing_keywords TEXT NOT NULL, score INTEGER NOT NULL,
                timestamp_ms INTEGER NOT NULL, duration_sec INTEGER NOT NULL,
                metrics TEXT NULL, synced_at_ms INTEGER NULL)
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
            raw.execute('''
              CREATE TABLE recordings (
                session_id TEXT NOT NULL PRIMARY KEY, path TEXT NOT NULL,
                created_at_ms INTEGER NOT NULL)
            ''');
            raw.execute(
              "INSERT INTO sessions VALUES ('old', 'en_hr_about_you', 't', '[]', '[]', 50, 1, 60, NULL, 5)",
            );
            raw.execute("INSERT INTO recordings VALUES ('old', '/r/old.wav', 1)");
            raw.execute('PRAGMA user_version = 3');
          },
        ),
        closeStreamsSynchronously: true,
      ),
    );
    addTearDown(v3.close);

    expect((await v3.allSessions()).single.sessionId, 'old');
    expect(await v3.recordingPath('old'), '/r/old.wav');

    await v3.saveCoachReview('old', review);
    expect((await v3.watchCoachReview('old').first)!.model, 'lite');
  });
}
