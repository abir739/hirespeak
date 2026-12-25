import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/question.dart';
import 'package:hirespeak/data/questions/personal_questions.dart';
import 'package:hirespeak/data/questions/question_bank.dart';

Map<String, Object?> _q(String id) => {
      'id': id,
      'language': 'en',
      'category': 'cv',
      'text': 'Question $id',
      'modelAnswer': 'Answer $id',
    };

Question _question(String id) => Question(
      id: id,
      language: PracticeLanguage.en,
      category: QuestionCategory.hr,
      text: id,
      modelAnswer: id,
      keywords: const [],
    );

void main() {
  group('parse', () {
    test('accepts questions whose ids start with me_', () {
      final questions = PersonalQuestions.parse(jsonEncode({
        'questions': [_q('me_intro'), _q('me_payments')],
      }));
      expect(questions.map((q) => q.id), ['me_intro', 'me_payments']);
    });

    test('rejects ids without the me_ prefix and names them', () {
      expect(
        () => PersonalQuestions.parse(jsonEncode({
          'questions': [_q('me_ok'), _q('en_hr_about_you')],
        })),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('en_hr_about_you'))),
      );
    });

    test('rejects an empty file', () {
      expect(() => PersonalQuestions.parse('{"questions": []}'), throwsFormatException);
    });

    test('rejects invalid JSON', () {
      expect(() => PersonalQuestions.parse('not json'), throwsFormatException);
    });
  });

  test('merge adds personal questions after the built-in ones', () {
    final builtIn = QuestionBank([_question('en_a')]);
    final merged = PersonalQuestions.merge(builtIn, [_question('me_b')]);

    expect(merged.questions.map((q) => q.id), ['en_a', 'me_b']);
  });

  test('merge ignores anything that is not a valid personal question', () {
    final builtIn = QuestionBank([_question('en_a')]);
    final merged = PersonalQuestions.merge(builtIn, [_question('en_a'), _question('other')]);

    expect(merged.questions.map((q) => q.id), ['en_a']);
  });
}
