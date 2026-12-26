import 'practice_language.dart';

/// A job offer the user prepares for, with the questions made for it.
class Job {
  const Job({
    required this.id,
    required this.role,
    required this.language,
    required this.skills,
    required this.description,
    required this.createdAtMs,
    this.company,
  });

  final String id;

  /// The job title, as written in the offer.
  final String role;

  /// Null when the offer doesn't name the company.
  final String? company;

  /// The language of the interview questions.
  final PracticeLanguage language;

  /// The main skills the offer asks for, most important first.
  final List<String> skills;

  /// The pasted job description.
  final String description;
  final int createdAtMs;

  /// The tag on every question made for this job.
  String get tag => tagFor(id);

  static String tagFor(String jobId) => 'job:$jobId';

  /// The id prefix of the questions made for this job.
  static String questionIdPrefix(String jobId) => 'me_job_${jobId}_';

  Map<String, Object?> toJson() => {
        'id': id,
        'role': role,
        if (company != null) 'company': company,
        'language': language.code,
        'skills': skills,
        'description': description,
        'createdAtMs': createdAtMs,
      };

  static Job fromJson(Map<String, Object?> json) => Job(
        id: json['id']! as String,
        role: json['role']! as String,
        company: json['company'] as String?,
        language: PracticeLanguage.fromCode(json['language']! as String),
        skills: List.unmodifiable((json['skills'] as List? ?? const []).cast<String>()),
        description: json['description'] as String? ?? '',
        createdAtMs: (json['createdAtMs']! as num).toInt(),
      );
}
