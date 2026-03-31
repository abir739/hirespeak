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
}

