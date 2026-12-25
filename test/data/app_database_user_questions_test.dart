import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/local/app_database.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/question.dart';
import 'package:hirespeak/data/models/stored_user_question.dart';

import '../helpers/test_data.dart';

Question question(String id, {String text = 'Question'}) => Question(
      id: id,
      language: PracticeLanguage.fr,
      category: QuestionCategory.cv,
      text: text,
      modelAnswer: 'Réponse',
      keywords: const ['réponse'],
    );

StoredUserQuestion stored(String id, int updatedAtMs, {bool deleted = false, String text = 'Remote'}) =>
    StoredUserQuestion(id: id, json: question(id, text: text).toJson(), deleted: deleted, updatedAtMs: updatedAtMs);

void main() {
  late AppDatabase db;

  setUp(() => db = memoryDatabase());
  tearDown(() => db.close());

  test('imported questions are watched in id order with all fields', () async {
    await db.upsertUserQuestions([question('me_b'), question('me_a')], nowMs: 1);

    final questions = await db.watchUserQuestions().first;

    expect(questions.map((q) => q.id), ['me_a', 'me_b']);
    expect(questions.first.language, PracticeLanguage.fr);
    expect(questions.first.keywords, ['réponse']);
  });

  test('importing the same id again replaces the question', () async {
    await db.upsertUserQuestions([question('me_a', text: 'v1')], nowMs: 1);
    await db.upsertUserQuestions([question('me_a', text: 'v2')], nowMs: 2);

    final questions = await db.watchUserQuestions().first;
    expect(questions.single.text, 'v2');
  });

  test('deleting keeps unsynced tombstones and hides the questions', () async {
    await db.upsertUserQuestions([question('me_a')], nowMs: 1);
    await db.markUserQuestionsSynced(await db.unsyncedUserQuestions(), syncedAtMs: 2);

    await db.deleteAllUserQuestions(nowMs: 3);

    expect(await db.watchUserQuestions().first, isEmpty);
    final tombstone = (await db.unsyncedUserQuestions()).single;
    expect(tombstone.deleted, isTrue);
    expect(tombstone.updatedAtMs, 3);
  });

  test('marking synced skips a question changed after it was read', () async {
    await db.upsertUserQuestions([question('me_a')], nowMs: 1);
    final readBeforeSync = await db.unsyncedUserQuestions();
    await db.upsertUserQuestions([question('me_a', text: 'edited')], nowMs: 2);

    await db.markUserQuestionsSynced(readBeforeSync, syncedAtMs: 3);

    expect((await db.unsyncedUserQuestions()).single.updatedAtMs, 2);
  });

  test('remote versions only replace older local ones', () async {
    await db.upsertUserQuestions([question('me_local_newer', text: 'local')], nowMs: 50);
    await db.upsertUserQuestions([question('me_local_older', text: 'local')], nowMs: 10);

    await db.applyRemoteUserQuestions([
      stored('me_local_newer', 20),
      stored('me_local_older', 30),
      stored('me_remote_only', 40),
    ], syncedAtMs: 60);

    final texts = {for (final q in await db.watchUserQuestions().first) q.id: q.text};
    expect(texts, {'me_local_newer': 'local', 'me_local_older': 'Remote', 'me_remote_only': 'Remote'});
  });

  test('a version 1 database is upgraded and keeps its sessions', () async {
    final v1 = AppDatabase(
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
            raw.execute(
              "INSERT INTO sessions VALUES ('old', 'en_hr_about_you', 't', '[]', '[]', 50, 1, 60, NULL)",
            );
            raw.execute('PRAGMA user_version = 1');
          },
        ),
        closeStreamsSynchronously: true,
      ),
    );
    addTearDown(v1.close);

    expect((await v1.allSessions()).single.sessionId, 'old');
    await v1.upsertUserQuestions([question('me_a')], nowMs: 1);
    expect((await v1.watchUserQuestions().first).single.id, 'me_a');
  });
}
