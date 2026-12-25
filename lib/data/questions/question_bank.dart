import 'dart:convert';

import '../models/practice_language.dart';
import '../models/question.dart';

/// All questions available to the app, indexed by id.
class QuestionBank {
  QuestionBank(Iterable<Question> questions)
      : questions = List.unmodifiable(questions),
        _byId = {for (final q in questions) q.id: q} {
    if (_byId.length != this.questions.length) {
      final seen = <String>{};
      final duplicate = this.questions.firstWhere((q) => !seen.add(q.id));
      throw FormatException('Duplicate question id "${duplicate.id}"');
    }
  }

  /// Parses question-bank JSON documents of the form
  /// `{"questions": [ {...}, ... ]}` and merges them.
  factory QuestionBank.fromJsonDocuments(Iterable<String> documents) {
    final questions = <Question>[];
    for (final document in documents) {
      final decoded = jsonDecode(document);
      if (decoded is! Map || decoded['questions'] is! List) {
        throw const FormatException('Question file must be {"questions": [...]}');
      }
      for (final raw in decoded['questions'] as List) {
        if (raw is! Map) throw const FormatException('Each question must be a JSON object');
        questions.add(Question.fromJson(raw.cast<String, Object?>()));
      }
    }
    return QuestionBank(questions);
  }

  final List<Question> questions;
  final Map<String, Question> _byId;

  Question? byId(String id) => _byId[id];

  List<Question> filter({
    Set<PracticeLanguage>? languages,
    QuestionCategory? category,
  }) {
    return questions.where((q) {
      if (languages != null && !languages.contains(q.language)) return false;
      if (category != null && q.category != category) return false;
      return true;
    }).toList();
  }
}
