import '../models/question.dart';
import 'question_bank.dart';

/// Rules for questions the user imports from their own JSON file.
///
/// Personal questions use the same format as the built-in bank, but their
/// ids must start with [idPrefix]. That keeps them from ever colliding with
/// built-in ids, and makes them easy to recognise.
class PersonalQuestions {
  const PersonalQuestions._();

  static const idPrefix = 'me_';

  static bool isPersonal(String questionId) => questionId.startsWith(idPrefix);

  /// Parses an imported file. Throws [FormatException] with a message that
  /// can be shown to the user.
  static List<Question> parse(String document) {
    final questions = QuestionBank.fromJsonDocuments([document]).questions;
    if (questions.isEmpty) {
      throw const FormatException('The file contains no questions.');
    }
    final wrongIds = questions.where((q) => !isPersonal(q.id)).map((q) => q.id).toList();
    if (wrongIds.isNotEmpty) {
      throw FormatException(
        'Personal question ids must start with "$idPrefix": ${wrongIds.take(3).join(', ')}',
      );
    }
    return questions;
  }

  /// The built-in bank plus the user's questions.
  static QuestionBank merge(QuestionBank builtIn, List<Question> personal) {
    return QuestionBank([
      ...builtIn.questions,
      ...personal.where((q) => isPersonal(q.id) && builtIn.byId(q.id) == null),
    ]);
  }
}
