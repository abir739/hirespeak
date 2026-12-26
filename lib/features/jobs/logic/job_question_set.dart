import '../../../data/models/job.dart';
import '../../../data/models/practice_language.dart';
import '../../../data/models/question.dart';
import '../../../core/text/text_normalizer.dart';
import '../../coach/logic/model_json.dart';
import 'job_prompt.dart';

/// One question the model made for a job, checked.
class JobQuestionDraft {
  const JobQuestionDraft({
    required this.category,
    required this.text,
    required this.intent,
    required this.modelAnswer,
    required this.keywords,
  });

  final QuestionCategory category;
  final String text;
  final String intent;
  final String modelAnswer;
  final List<String> keywords;

  static const maxKeywords = 5;

  static JobQuestionDraft fromJson(Object? raw) {
    final json = jsonObject(raw, 'question');
    final QuestionCategory category;
    try {
      category = QuestionCategory.fromName(jsonText(json['category'], 'category', max: 40));
    } on FormatException {
      throw const FormatException('"category" is not a known category');
    }

    // Keywords are matched in the transcript: keep short, distinct ones.
    final seen = <String>{};
    final keywords = <String>[
      for (final k in jsonList(json['keywords'], 'keywords', max: maxKeywords))
        if (k is String && k.trim().isNotEmpty && k.trim().length <= 40 && seen.add(TextNormalizer.normalize(k)))
          k.trim(),
    ];
    if (keywords.isEmpty) throw const FormatException('"keywords" has no usable keyword');

    final text = jsonText(json['text'], 'text', max: 400);
    if (text.contains('[')) throw const FormatException('"text" contains a placeholder');

    return JobQuestionDraft(
      category: category,
      text: text,
      intent: jsonText(json['intent'], 'intent', max: 400),
      modelAnswer: jsonText(json['modelAnswer'], 'modelAnswer', max: 3000),
      keywords: List.unmodifiable(keywords),
    );
  }
}

/// The model's answer for one job offer, checked before anything is saved.
class JobQuestionSet {
  const JobQuestionSet({required this.role, required this.skills, required this.questions, this.company});

  final String role;
  final String? company;
  final List<String> skills;
  final List<JobQuestionDraft> questions;

  static const maxSkills = 8;

  /// Fewer usable questions than this, and the answer is rejected.
  static const minQuestions = 4;

  /// Validates the decoded JSON from the model. Single bad questions are
  /// dropped; the set is rejected when too few are left.
  static JobQuestionSet fromModel(Object? raw) {
    final json = jsonObject(raw, 'answer');

    final rawCompany = json['company'];
    final company = rawCompany is String && rawCompany.trim().isNotEmpty
        ? jsonText(rawCompany, 'company', max: 150)
        : null;

    final skills = <String>[
      for (final s in jsonList(json['skills'] ?? const [], 'skills', max: maxSkills))
        if (s is String && s.trim().isNotEmpty && s.trim().length <= 60) s.trim(),
    ];

    final questions = <JobQuestionDraft>[];
    final seenTexts = <String>{};
    for (final q in jsonList(json['questions'], 'questions', max: JobPrompt.questionCount)) {
      try {
        final draft = JobQuestionDraft.fromJson(q);
        if (seenTexts.add(TextNormalizer.normalize(draft.text))) questions.add(draft);
      } on FormatException {
        // One bad question doesn't spoil the others.
      }
    }
    if (questions.length < minQuestions) {
      throw FormatException('Only ${questions.length} usable questions');
    }

    return JobQuestionSet(
      role: jsonText(json['role'], 'role', max: 150),
      company: company,
      skills: List.unmodifiable(skills),
      questions: List.unmodifiable(questions),
    );
  }

  /// The job and its questions, ready to save.
  (Job, List<Question>) toJob({
    required String jobId,
    required PracticeLanguage language,
    required String description,
    required int createdAtMs,
  }) {
    final job = Job(
      id: jobId,
      role: role,
      company: company,
      language: language,
      skills: skills,
      description: description.trim(),
      createdAtMs: createdAtMs,
    );
    final prefix = Job.questionIdPrefix(jobId);
    return (
      job,
      [
        for (final (i, q) in questions.indexed)
          Question(
            id: '$prefix${i + 1}',
            language: language,
            category: q.category,
            text: q.text,
            intent: q.intent,
            modelAnswer: q.modelAnswer,
            keywords: q.keywords,
            tags: [job.tag],
            difficulty: 2,
          ),
      ],
    );
  }
}
