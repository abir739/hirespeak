import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/question.dart';
import 'package:hirespeak/data/questions/question_bank.dart';

Map<String, Object?> _q(String id, String language, String category) => {
      'id': id,
      'language': language,
      'category': category,
      'text': 'Question $id',
      'modelAnswer': 'Answer $id',
    };

String _doc(List<Map<String, Object?>> questions) => jsonEncode({'questions': questions});

void main() {
  test('merges several documents and finds questions by id', () {
    final bank = QuestionBank.fromJsonDocuments([
      _doc([_q('en_1', 'en', 'hr')]),
      _doc([_q('fr_1', 'fr', 'technical')]),
    ]);

    expect(bank.questions.map((q) => q.id), ['en_1', 'fr_1']);
    expect(bank.byId('fr_1')?.language, PracticeLanguage.fr);
    expect(bank.byId('missing'), isNull);
  });

  test('filters by language and category', () {
    final bank = QuestionBank.fromJsonDocuments([
      _doc([
        _q('en_hr', 'en', 'hr'),
        _q('en_tech', 'en', 'technical'),
        _q('fr_hr', 'fr', 'hr'),
      ]),
    ]);

    expect(bank.filter(languages: {PracticeLanguage.fr}).map((q) => q.id), ['fr_hr']);
    expect(bank.filter(category: QuestionCategory.hr).map((q) => q.id), ['en_hr', 'fr_hr']);
    expect(
      bank.filter(languages: {PracticeLanguage.en}, category: QuestionCategory.technical).map((q) => q.id),
      ['en_tech'],
    );
    expect(bank.filter().length, 3);
  });

  test('rejects duplicate ids across documents', () {
    expect(
      () => QuestionBank.fromJsonDocuments([
        _doc([_q('same', 'en', 'hr')]),
        _doc([_q('same', 'fr', 'hr')]),
      ]),
      throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('"same"'))),
    );
  });

  test('rejects documents without a questions list', () {
    expect(() => QuestionBank.fromJsonDocuments(['{"items": []}']), throwsFormatException);
    expect(() => QuestionBank.fromJsonDocuments(['{"questions": ["x"]}']), throwsFormatException);
  });
}
