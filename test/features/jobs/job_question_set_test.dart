import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/models/job.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/question.dart';
import 'package:hirespeak/data/questions/personal_questions.dart';
import 'package:hirespeak/features/jobs/logic/job_prompt.dart';
import 'package:hirespeak/features/jobs/logic/job_question_set.dart';

import 'job_samples.dart';

void main() {
  group('the model answer is checked', () {
    test('a valid answer is read in full', () {
      final set = JobQuestionSet.fromModel(sampleSetJson());
      expect(set.role, 'Senior Flutter Developer');
      expect(set.company, 'Lumen Health');
      expect(set.skills, ['Flutter', 'Riverpod', 'Testing']);
      expect(set.questions, hasLength(8));
      expect(set.questions.first.category, QuestionCategory.hr);
      expect(set.questions.first.keywords, ['offline', 'sync', 'tests']);
    });

    test('an empty company means the offer does not name one', () {
      expect(JobQuestionSet.fromModel(sampleSetJson(company: '  ')).company, isNull);
    });

    test('single bad questions are dropped, the others kept', () {
      final json = sampleSetJson();
      final questions = json['questions']! as List;
      questions[0] = <String, Object?>{...questions[0] as Map<String, Object?>, 'category': 'small talk'};
      questions[1] = <String, Object?>{...questions[1] as Map<String, Object?>, 'text': ''};
      questions[2] = <String, Object?>{...questions[2] as Map<String, Object?>, 'keywords': <String>[]};
      questions[3] = <String, Object?>{...questions[3] as Map<String, Object?>, 'text': 'Tell me about [project name].'};
      expect(JobQuestionSet.fromModel(json).questions, hasLength(4));
    });

    test('the same question twice is kept once', () {
      final json = sampleSetJson();
      final questions = json['questions']! as List;
      questions[1] = <String, Object?>{...questions[1] as Map<String, Object?>, 'text': '  question NUMBER 1 '};
      expect(JobQuestionSet.fromModel(json).questions, hasLength(7));
    });

    test('too few usable questions reject the whole answer', () {
      expect(() => JobQuestionSet.fromModel(sampleSetJson(count: 3)), throwsFormatException);
    });

    test('keywords are trimmed, deduplicated and kept short', () {
      final json = sampleSetJson();
      (json['questions']! as List)[0] = {
        ...sampleQuestion('hr', 'Why us?'),
        'keywords': [' deadline ', 'Deadline', 'x' * 41, 'code review'],
      };
      expect(JobQuestionSet.fromModel(json).questions.first.keywords, ['deadline', 'code review']);
    });

    test('a missing role or a wrong shape is rejected', () {
      expect(() => JobQuestionSet.fromModel({...sampleSetJson(), 'role': ''}), throwsFormatException);
      expect(() => JobQuestionSet.fromModel(['not', 'an', 'object']), throwsFormatException);
      expect(() => JobQuestionSet.fromModel({...sampleSetJson(), 'questions': 'none'}), throwsFormatException);
    });
  });

  test('the job and its questions are ready to save as personal questions', () {
    final (job, questions) = JobQuestionSet.fromModel(sampleSetJson()).toJob(
      jobId: 'abc',
      language: PracticeLanguage.fr,
      description: '  The offer.  ',
      createdAtMs: 7,
    );
    expect(job.id, 'abc');
    expect(job.description, 'The offer.');
    expect(job.language, PracticeLanguage.fr);
    expect(questions.map((q) => q.id), [for (var i = 1; i <= 8; i++) 'me_job_abc_$i']);
    expect(questions.every((q) => PersonalQuestions.isPersonal(q.id)), isTrue);
    expect(questions.every((q) => q.language == PracticeLanguage.fr && q.tags.contains(job.tag)), isTrue);
    // Saved questions must load like any other personal question.
    for (final q in questions) {
      expect(Question.fromJson(q.toJson()).id, q.id);
    }
    expect(Job.fromJson(job.toJson()).toJson(), job.toJson());
  });

  group('prompt', () {
    test('the schema asks for every field the check reads', () {
      final schema = JobPrompt.responseSchema();
      final props = schema['properties']! as Map;
      expect((schema['required']! as List).toSet(), props.keys.toSet());
      final question = ((props['questions']! as Map)['items']! as Map);
      expect((question['required']! as List).toSet(), (question['properties']! as Map).keys.toSet());
      final categories = ((question['properties']! as Map)['category']! as Map)['enum']! as List;
      for (final c in categories) {
        expect(() => QuestionCategory.fromName(c as String), returnsNormally);
      }
      expect(JobPrompt.questionCount, 8);
    });

    test('it is written for the interview language', () {
      final en = JobPrompt.systemInstruction(PracticeLanguage.en);
      final fr = JobPrompt.systemInstruction(PracticeLanguage.fr);
      expect(en, contains('in English'));
      expect(fr, contains('in French (France)'));
      expect(fr, contains('gender is unknown'));
      expect(en, isNot(contains('gender')));
    });

    test('the background is only sent when there is one, and long text is cut', () {
      final without = JobPrompt.userContent(const JobRequest(description: 'Offer', language: PracticeLanguage.en));
      expect(without, isNot(contains('candidateBackground')));

      final long = JobPrompt.userContent(
        JobRequest(description: 'a' * 20000, language: PracticeLanguage.en, background: 'Flutter dev'),
      );
      expect(long, contains('candidateBackground'));
      expect(long.length, lessThan(JobPrompt.maxDescriptionChars + 200));
    });
  });
}
