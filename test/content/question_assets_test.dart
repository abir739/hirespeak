// Quality gate for the bundled question bank in assets/questions/.
//
// These tests read the real JSON files, so a broken or inconsistent edit to
// the content fails CI just like broken code.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/core/text/text_normalizer.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/question.dart';
import 'package:hirespeak/data/questions/personal_questions.dart';
import 'package:hirespeak/data/questions/question_bank.dart';

void main() {
  final files = Directory('assets/questions')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  final bank = QuestionBank.fromJsonDocuments(files.map((f) => f.readAsStringSync()));

  test('there is a question file per language', () {
    final names = files.map((f) => f.uri.pathSegments.last).toSet();
    for (final language in PracticeLanguage.values) {
      expect(names, contains('${language.code}.json'));
    }
  });

  test('every language covers every category', () {
    for (final language in PracticeLanguage.values) {
      for (final category in QuestionCategory.values) {
        expect(
          bank.filter(languages: {language}, category: category),
          isNotEmpty,
          reason: 'No ${category.name} question in ${language.code}',
        );
      }
    }
  });

  for (final q in bank.questions) {
    group(q.id, () {
      test('id starts with its language code, never the personal prefix', () {
        expect(q.id, startsWith('${q.language.code}_'));
        expect(PersonalQuestions.isPersonal(q.id), isFalse);
      });

      test('has an intent and 4 to 8 keywords', () {
        expect(q.intent, isNotEmpty);
        expect(q.keywords.length, inInclusiveRange(4, 8));
      });

      test('model answer contains every keyword', () {
        final answer = TextNormalizer.normalize(q.modelAnswer);
        for (final keyword in q.keywords) {
          expect(
            TextNormalizer.containsAtWordStart(answer, TextNormalizer.normalize(keyword)),
            isTrue,
            reason: 'Keyword "$keyword" is not in the model answer',
          );
        }
      });

      test('model answer fits in about 90 seconds of speech', () {
        final words = TextNormalizer.wordCount(TextNormalizer.normalize(q.modelAnswer));
        expect(words, inInclusiveRange(30, 140));
      });
    });
  }
}
