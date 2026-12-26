import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/local/app_database.dart';
import 'package:hirespeak/data/models/job.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/question.dart';

import '../helpers/test_data.dart';

Job job(String id, {int at = 1}) => Job(
      id: id,
      role: 'Flutter Developer $id',
      company: 'Lumen',
      language: PracticeLanguage.en,
      skills: const ['Flutter'],
      description: 'The offer.',
      createdAtMs: at,
    );

Question question(String id, {String? jobId}) => Question(
      id: id,
      language: PracticeLanguage.en,
      category: QuestionCategory.technical,
      text: 'Question $id?',
      modelAnswer: 'Answer.',
      keywords: const ['flutter'],
      tags: [if (jobId != null) Job.tagFor(jobId)],
    );

void main() {
  late AppDatabase db;

  setUp(() => db = memoryDatabase());
  tearDown(() => db.close());

  test('a job is saved with its questions, newest job first', () async {
    await db.saveJob(job('a', at: 1), [question('me_job_a_1', jobId: 'a')], nowMs: 1);
    await db.saveJob(job('b', at: 2), [question('me_job_b_1', jobId: 'b')], nowMs: 2);

    final jobs = await db.watchJobs().first;
    expect(jobs.map((j) => j.id), ['b', 'a']);
    expect(jobs.last.toJson(), job('a', at: 1).toJson());
    expect((await db.watchUserQuestions().first).map((q) => q.id), ['me_job_a_1', 'me_job_b_1']);
    // New questions are waiting to sync.
    expect(await db.unsyncedUserQuestions(), hasLength(2));
  });

  test('deleting a job deletes only its own questions, with tombstones for sync', () async {
    await db.saveJob(job('ab'), [question('me_job_ab_1', jobId: 'ab'), question('me_job_ab_2', jobId: 'ab')], nowMs: 1);
    await db.saveJob(job('abc'), [question('me_job_abc_1', jobId: 'abc')], nowMs: 1);
    await db.upsertUserQuestions([question('me_mine')], nowMs: 1);

    await db.deleteJob('ab', nowMs: 5);

    expect((await db.watchJobs().first).map((j) => j.id), ['abc']);
    expect((await db.watchUserQuestions().first).map((q) => q.id), ['me_job_abc_1', 'me_mine']);
    final tombstones = (await db.allUserQuestionRecords()).where((r) => r.deleted);
    expect(tombstones.map((r) => r.id), unorderedEquals(['me_job_ab_1', 'me_job_ab_2']));
    expect(tombstones.every((r) => r.updatedAtMs == 5), isTrue);
  });

  test('the background is kept on this device only, empty by default', () async {
    expect(await db.readAiBackground(), '');
    expect(await db.watchAiBackground().first, '');
    await db.writeAiBackground('Flutter developer, 3 years.', nowMs: 1);
    expect(await db.readAiBackground(), 'Flutter developer, 3 years.');
    expect(await db.readSettings(), isNull);
  });

  test('a version 4 database gains the jobs table and keeps its data', () async {
    final v4 = AppDatabase(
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
            raw.execute('''
              CREATE TABLE coach_reviews (
                session_id TEXT NOT NULL PRIMARY KEY, json TEXT NOT NULL,
                model TEXT NOT NULL, created_at_ms INTEGER NOT NULL)
            ''');
            raw.execute(
              "INSERT INTO sessions VALUES ('old', 'en_hr_about_you', 't', '[]', '[]', 50, 1, 60, NULL, 5)",
            );
            raw.execute("INSERT INTO coach_reviews VALUES ('old', '{\"summary\":\"Good.\"}', 'lite', 1)");
            raw.execute('PRAGMA user_version = 4');
          },
        ),
        closeStreamsSynchronously: true,
      ),
    );
    addTearDown(v4.close);

    expect((await v4.allSessions()).single.sessionId, 'old');
    expect((await v4.watchCoachReview('old').first)!.model, 'lite');

    await v4.saveJob(job('a'), [question('me_job_a_1', jobId: 'a')], nowMs: 1);
    expect((await v4.watchJobs().first).single.id, 'a');
  });

  test('sessions are unaffected by jobs', () async {
    await db.insertSession(session('s1', questionId: 'me_job_a_1'));
    await db.saveJob(job('a'), [question('me_job_a_1', jobId: 'a')], nowMs: 1);
    await db.deleteJob('a', nowMs: 2);
    expect((await db.allSessions()).single.questionId, 'me_job_a_1');
  });
}
