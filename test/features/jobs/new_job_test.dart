import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/core/speech/speech_providers.dart';
import 'package:hirespeak/data/data_providers.dart';
import 'package:hirespeak/data/local/app_database.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/question.dart';
import 'package:hirespeak/data/models/user_settings.dart';
import 'package:hirespeak/data/questions/question_bank.dart';
import 'package:hirespeak/features/coach/logic/answer_coach.dart';
import 'package:hirespeak/features/jobs/logic/job_maker.dart';
import 'package:hirespeak/features/jobs/logic/job_prompt.dart';
import 'package:hirespeak/features/jobs/logic/job_question_set.dart';
import 'package:hirespeak/features/jobs/logic/jobs_providers.dart';
import 'package:hirespeak/features/practice/logic/practice_run.dart';
import 'package:hirespeak/features/practice/logic/question_bank_provider.dart';
import 'package:hirespeak/features/practice/ui/practice_session_screen.dart';
import 'package:hirespeak/main.dart';

import '../../helpers/speech_fakes.dart';
import '../../helpers/test_data.dart';
import 'job_samples.dart';

class FakeJobMaker implements JobMaker {
  final requests = <JobRequest>[];
  CoachException? error;

  @override
  Future<(JobQuestionSet, String)> make(JobRequest request) async {
    requests.add(request);
    if (error case final e?) throw e;
    return (JobQuestionSet.fromModel(sampleSetJson()), 'lite');
  }
}

final oneBuiltIn = QuestionBank(const [
  Question(
    id: 'en_hr_about_you',
    language: PracticeLanguage.en,
    category: QuestionCategory.hr,
    text: 'Tell me about yourself.',
    modelAnswer: 'I build apps.',
    keywords: ['apps'],
  ),
]);

void main() {
  late AppDatabase db;
  late FakeJobMaker maker;

  setUp(() {
    db = memoryDatabase();
    maker = FakeJobMaker();
  });
  tearDown(() => db.close());

  ProviderContainer container({JobMaker? withMaker}) {
    final c = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        jobMakerProvider.overrideWithValue(withMaker),
        builtInQuestionBankProvider.overrideWithValue(QuestionBank(const [])),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  group('making questions for a job', () {
    test('saves the job, its questions and the background', () async {
      final c = container(withMaker: maker);
      final sub = c.listen(newJobProvider, (_, _) {});
      addTearDown(sub.close);

      final id = await c.read(newJobProvider.notifier).create(
            description: sampleDescription,
            language: PracticeLanguage.fr,
            background: ' Flutter developer ',
          );

      expect(id, isNotNull);
      expect(c.read(newJobProvider).error, isNull);
      expect(maker.requests.single.language, PracticeLanguage.fr);
      expect(maker.requests.single.background, ' Flutter developer ');
      final job = (await db.watchJobs().first).single;
      expect(job.id, id);
      expect(job.company, 'Lumen Health');
      final questions = await db.watchUserQuestions().first;
      expect(questions, hasLength(8));
      expect(questions.every((q) => q.language == PracticeLanguage.fr && q.tags.contains(job.tag)), isTrue);
      expect(await db.readAiBackground(), 'Flutter developer');
    });

    test('a short description is refused before calling the AI', () async {
      final c = container(withMaker: maker);
      final sub = c.listen(newJobProvider, (_, _) {});
      addTearDown(sub.close);

      final id = await c.read(newJobProvider.notifier).create(description: 'Flutter dev', language: PracticeLanguage.en);

      expect(id, isNull);
      expect(c.read(newJobProvider).error, contains('too short'));
      expect(maker.requests, isEmpty);
    });

    test('without the AI, it says so', () async {
      final c = container();
      final sub = c.listen(newJobProvider, (_, _) {});
      addTearDown(sub.close);

      await c.read(newJobProvider.notifier).create(description: sampleDescription, language: PracticeLanguage.en);

      expect(c.read(newJobProvider).error, contains('not set up'));
    });

    test('an AI failure is shown and nothing is saved', () async {
      maker.error = const CoachQuotaExceeded();
      final c = container(withMaker: maker);
      final sub = c.listen(newJobProvider, (_, _) {});
      addTearDown(sub.close);

      final id = await c.read(newJobProvider.notifier).create(description: sampleDescription, language: PracticeLanguage.en);

      expect(id, isNull);
      expect(c.read(newJobProvider).error, const CoachQuotaExceeded().message);
      expect(c.read(newJobProvider).loading, isFalse);
      expect(await db.watchJobs().first, isEmpty);
    });

    test('deleting a job removes its questions', () async {
      final c = container(withMaker: maker);
      final sub = c.listen(newJobProvider, (_, _) {});
      addTearDown(sub.close);
      final id = (await c.read(newJobProvider.notifier).create(description: sampleDescription, language: PracticeLanguage.en))!;
      expect(await db.watchUserQuestions().first, hasLength(8));

      await c.read(jobActionsProvider).delete(id);

      expect(await db.watchJobs().first, isEmpty);
      expect(await db.watchUserQuestions().first, isEmpty);
    });
  });

  test('a practice filter can keep only one job\'s questions', () {
    final (_, a) = JobQuestionSet.fromModel(sampleSetJson()).toJob(
      jobId: 'a',
      language: PracticeLanguage.en,
      description: 'A',
      createdAtMs: 1,
    );
    final (_, b) = JobQuestionSet.fromModel(sampleSetJson(count: 4)).toJob(
      jobId: 'b',
      language: PracticeLanguage.en,
      description: 'B',
      createdAtMs: 1,
    );
    final bank = QuestionBank([...a, ...b]);
    expect(PracticeFilter(languages: const {PracticeLanguage.en}, jobId: 'b').apply(bank).map((q) => q.id), [
      for (var i = 1; i <= 4; i++) 'me_job_b_$i',
    ]);
    expect(const PracticeFilter(languages: {PracticeLanguage.en}).apply(bank), hasLength(12));
    expect(const PracticeFilter(languages: {PracticeLanguage.fr}, jobId: 'b').apply(bank), isEmpty);
  });

  testWidgets('paste an offer, get questions, and start practising them', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);
    final c = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        jobMakerProvider.overrideWithValue(maker),
        // Home needs one built-in question for the question of the day.
        builtInQuestionBankProvider.overrideWithValue(oneBuiltIn),
        speechEngineProvider.overrideWithValue(FakeEngine(FakeModel())),
        answerRecorderFactoryProvider.overrideWithValue(FakeRecorder.new),
      ],
    );
    addTearDown(c.dispose);
    await tester.runAsync(
      () => db.writeSettings(TimestampedSettings(UserSettings.initial.copyWith(onboardingCompleted: true), 1)),
    );
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const HireSpeakApp()));
    await tester.pumpAndSettle();

    Future<void> tapAndWait(String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.tap(find.text(text));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tapAndWait('My job offers');
    expect(find.text('No job offers yet.'), findsOneWidget);
    await tapAndWait('Add a job offer');

    await tester.enterText(find.widgetWithText(TextField, 'Job description'), sampleDescription);
    await tester.pump();
    await tapAndWait('Make my questions');
    expect(find.text('Send text to the AI?'), findsOneWidget);
    await tapAndWait('Send');

    expect(maker.requests.single.language, PracticeLanguage.en);
    expect(find.text('Senior Flutter Developer'), findsOneWidget);
    expect(find.text('Practise these 8 questions'), findsOneWidget);
    expect(find.text('Question number 1?'), findsOneWidget);

    await tapAndWait('Practise these 8 questions');
    expect(c.read(practiceRunProvider)?.filter.jobId, isNotNull);
    final run = c.read(practiceRunProvider)!;
    expect(run.currentQuestionId, startsWith('me_job_'));
    expect(find.byType(PracticeSessionScreen), findsOneWidget);
  });
}
