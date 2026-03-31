import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/question.dart';
import '../../../data/seed/question_seed.dart';

final questionLibraryProvider = Provider<QuestionLibrary>((ref) {
  return QuestionLibrary(QuestionSeed.questions);
});

class QuestionLibrary {
  QuestionLibrary(this.questions);

  final List<Question> questions;

  Set<String> get allRoles => questions.expand((q) => q.roles).toSet();
  Set<String> get allTypes => questions.map((q) => q.type.name).toSet();

  Question byId(String id) => questions.firstWhere((q) => q.id == id);
}

