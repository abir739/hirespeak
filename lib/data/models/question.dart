enum QuestionType { hr, behavioural, tech }

class Question {
  const Question({
    required this.id,
    required this.text,
    required this.type,
    required this.roles,
    required this.modelAnswer,
    required this.keywords,
    this.difficulty = 1,
  });

  final String id;
  final String text;
  final QuestionType type;
  final List<String> roles;
  final String modelAnswer;
  final List<String> keywords;
  final int difficulty;

  Map<String, Object?> toJson() => {
        'id': id,
        'text': text,
        'type': type.name,
        'roles': roles,
        'modelAnswer': modelAnswer,
        'keywords': keywords,
        'difficulty': difficulty,
      };

  static Question fromJson(Map<String, Object?> json) {
    final typeRaw = (json['type'] as String? ?? 'tech').toLowerCase();
    final normalizedType = switch (typeRaw) {
      'hr' => QuestionType.hr,
      'behavioral' || 'behavioural' => QuestionType.behavioural,
      _ => QuestionType.tech,
    };

    return Question(
      id: json['id'] as String,
      text: (json['text'] as String?) ?? '',
      type: normalizedType,
      roles: (json['roles'] as List?)?.cast<String>() ?? const [],
      modelAnswer: (json['modelAnswer'] as String?) ?? '',
      keywords: (json['keywords'] as List?)?.cast<String>() ?? const [],
      difficulty: (json['difficulty'] as num?)?.round() ?? 1,
    );
  }
}

