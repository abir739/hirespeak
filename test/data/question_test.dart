import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/question.dart';

Map<String, Object?> _validJson() => {
      'id': 'fr_hr_test',
      'language': 'fr',
      'category': 'hr',
      'text': 'Présentez-vous.',
      'intent': 'Clarté.',
      'modelAnswer': 'Je suis développeuse mobile.',
      'keywords': ['développeuse'],
      'tags': ['intro'],
      'difficulty': 2,
    };

void main() {
  test('parses a valid question', () {
    final q = Question.fromJson(_validJson());

    expect(q.id, 'fr_hr_test');
    expect(q.language, PracticeLanguage.fr);
    expect(q.category, QuestionCategory.hr);
    expect(q.keywords, ['développeuse']);
    expect(q.difficulty, 2);
  });

  test('round-trips through toJson', () {
    final q = Question.fromJson(_validJson());
    expect(Question.fromJson(q.toJson()).toJson(), q.toJson());
  });

  test('accepts the American spelling "behavioral"', () {
    final json = _validJson()..['category'] = 'behavioral';
    expect(Question.fromJson(json).category, QuestionCategory.behavioural);
  });

  test('optional fields default sensibly', () {
    final json = _validJson()
      ..remove('intent')
      ..remove('tags')
      ..remove('difficulty');
    final q = Question.fromJson(json);

    expect(q.intent, '');
    expect(q.tags, isEmpty);
    expect(q.difficulty, 1);
  });

  group('rejects invalid data with the question id in the message', () {
    void expectError(Map<String, Object?> json, String fragment) {
      expect(
        () => Question.fromJson(json),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', contains(fragment))),
      );
    }

    test('missing id', () => expectError(_validJson()..remove('id'), 'without an "id"'));
    test('missing text', () => expectError(_validJson()..remove('text'), '"fr_hr_test": missing "text"'));
    test('unknown language', () => expectError(_validJson()..['language'] = 'de', '"fr_hr_test": Unknown language'));
    test('unknown category', () => expectError(_validJson()..['category'] = 'misc', '"fr_hr_test": Unknown question category'));
    test('difficulty out of range', () => expectError(_validJson()..['difficulty'] = 5, 'difficulty must be'));
    test('keywords not strings', () => expectError(_validJson()..['keywords'] = [1, 2], '"keywords" must be a list'));
  });
}
