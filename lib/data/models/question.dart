import 'practice_language.dart';

/// What kind of interview question this is.
enum QuestionCategory {
  /// Motivation, career story, salary, availability.
  hr('HR'),

  /// "Tell me about a time…" questions, answered with STAR.
  behavioural('Behavioural'),

  /// Technical knowledge questions for the user's field.
  technical('Technical'),

  /// Deep-dives into projects and experience from the user's CV.
  cv('CV deep-dive');

  const QuestionCategory(this.label);

  final String label;

  static QuestionCategory fromName(String name) {
    final normalized = name.trim().toLowerCase();
    if (normalized == 'behavioral') return QuestionCategory.behavioural;
    return QuestionCategory.values.firstWhere(
      (c) => c.name == normalized,
      orElse: () => throw FormatException('Unknown question category "$name"'),
    );
  }
}

/// One interview question with a model answer, in a single language.
class Question {
  const Question({
    required this.id,
    required this.language,
    required this.category,
    required this.text,
    required this.modelAnswer,
    required this.keywords,
    this.intent = '',
    this.tags = const [],
    this.difficulty = 1,
  });

  final String id;
  final PracticeLanguage language;
  final QuestionCategory category;

  /// The question as the interviewer asks it.
  final String text;

  /// What the interviewer is really testing with this question.
  final String intent;

  final String modelAnswer;

  /// Phrases a strong answer usually contains; used for keyword feedback.
  final List<String> keywords;

  /// Free-form topics, such as "flutter" or "testing".
  final List<String> tags;

  /// 1 (easy) to 3 (hard).
  final int difficulty;

  Map<String, Object?> toJson() => {
        'id': id,
        'language': language.code,
        'category': category.name,
        'text': text,
        'intent': intent,
        'modelAnswer': modelAnswer,
        'keywords': keywords,
        'tags': tags,
        'difficulty': difficulty,
      };

  /// Parses and validates one question. Throws [FormatException] with the
  /// question id when a required field is missing or invalid.
  static Question fromJson(Map<String, Object?> json) {
    final id = json['id'];
    if (id is! String || id.trim().isEmpty) {
      throw const FormatException('Question without an "id"');
    }

    String requireString(String key) {
      final value = json[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Question "$id": missing "$key"');
      }
      return value.trim();
    }

    List<String> stringList(String key) {
      final value = json[key];
      if (value == null) return const [];
      if (value is! List || value.any((e) => e is! String)) {
        throw FormatException('Question "$id": "$key" must be a list of strings');
      }
      return List.unmodifiable(value.cast<String>());
    }

    final difficulty = (json['difficulty'] as num?)?.round() ?? 1;
    if (difficulty < 1 || difficulty > 3) {
      throw FormatException('Question "$id": difficulty must be 1, 2 or 3');
    }

    try {
      return Question(
        id: id.trim(),
        language: PracticeLanguage.fromCode(requireString('language')),
        category: QuestionCategory.fromName(requireString('category')),
        text: requireString('text'),
        intent: (json['intent'] as String?)?.trim() ?? '',
        modelAnswer: requireString('modelAnswer'),
        keywords: stringList('keywords'),
        tags: stringList('tags'),
        difficulty: difficulty,
      );
    } on FormatException catch (e) {
      if (e.message.startsWith('Question "')) rethrow;
      throw FormatException('Question "$id": ${e.message}');
    }
  }
}
