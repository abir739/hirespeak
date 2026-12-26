import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/data_providers.dart';
import 'package:hirespeak/data/local/app_database.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/question.dart';
import 'package:hirespeak/data/questions/question_bank.dart';
import 'package:hirespeak/features/practice/logic/practice_run.dart';
import 'package:hirespeak/features/practice/logic/question_bank_provider.dart';

import '../../helpers/test_data.dart';

Question q(String id, {PracticeLanguage language = PracticeLanguage.en, QuestionCategory category = QuestionCategory.hr}) {
  return Question(id: id, language: language, category: category, text: id, modelAnswer: 'answer', keywords: const []);
}

void main() {
  group('NextQuestionPicker', () {
    final picker = NextQuestionPicker(random: Random(1));
    final a = q('a'), b = q('b'), c = q('c');

    test('returns null when nothing matches', () {
      expect(picker.pick(candidates: const [], history: const []), isNull);
    });

    test('questions never practised come first', () {
      final history = [session('1', questionId: 'a', score: 10), session('2', questionId: 'b', score: 20)];
      expect(picker.pick(candidates: [a, b, c], history: history), c);
    });

    test('then the weakest question by its latest score', () {
      final history = [
        session('1', questionId: 'a', score: 90, at: DateTime(2027, 1, 1)),
        session('2', questionId: 'a', score: 30, at: DateTime(2027, 1, 2)),
        session('3', questionId: 'b', score: 50, at: DateTime(2027, 1, 1)),
        session('4', questionId: 'b', score: 80, at: DateTime(2027, 1, 2)),
      ];
      expect(picker.pick(candidates: [a, b], history: history), a);
    });

    test('on equal scores, the least recently practised first', () {
      final history = [
        session('1', questionId: 'a', score: 50, at: DateTime(2027, 1, 2)),
        session('2', questionId: 'b', score: 50, at: DateTime(2027, 1, 1)),
      ];
      expect(picker.pick(candidates: [a, b], history: history), b);
    });

    test('skips questions answered in this practice', () {
      expect(picker.pick(candidates: [a, b], history: const [], answeredInRun: {'a'}), b);
    });

    test('when every question was answered, any question can come back', () {
      expect(picker.pick(candidates: [a], history: const [], answeredInRun: {'a'}), a);
    });
  });

  group('PracticeFilter', () {
    final bank = QuestionBank([
      q('en_1'),
      q('fr_1', language: PracticeLanguage.fr),
      q('en_2', category: QuestionCategory.technical),
      q('me_en_1'),
    ]);

    List<String> ids(PracticeFilter f) => f.apply(bank).map((q) => q.id).toList();

    test('keeps the chosen languages and category', () {
      expect(ids(const PracticeFilter(languages: {PracticeLanguage.fr})), ['fr_1']);
      expect(
        ids(const PracticeFilter(languages: {PracticeLanguage.en}, category: QuestionCategory.technical)),
        ['en_2'],
      );
    });

    test('only my questions keeps the imported ones', () {
      expect(ids(const PracticeFilter(languages: {PracticeLanguage.en}, onlyMine: true)), ['me_en_1']);
    });
  });

  group('PracticeRunController', () {
    late AppDatabase db;
    late ProviderContainer container;
    final bank = QuestionBank([
      q('en_1'),
      q('en_2'),
      q('en_3'),
      q('fr_1', language: PracticeLanguage.fr),
    ]);
    const english = PracticeFilter(languages: {PracticeLanguage.en});

    setUp(() {
      db = memoryDatabase();
      container = ProviderContainer(
        overrides: [
          builtInQuestionBankProvider.overrideWithValue(bank),
          appDatabaseProvider.overrideWithValue(db),
          nextQuestionPickerProvider.overrideWithValue(NextQuestionPicker(random: Random(7))),
        ],
      );
    });

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    PracticeRunController run() => container.read(practiceRunProvider.notifier);

    test('starts with a matching question', () async {
      final first = await run().start(english);
      expect(first, startsWith('en_'));
      expect(container.read(practiceRunProvider)!.currentQuestionId, first);
      expect(container.read(practiceRunProvider)!.answeredCount, 0);
    });

    test('does not start when no question matches', () async {
      final first = await run().start(const PracticeFilter(languages: {PracticeLanguage.fr}, onlyMine: true));
      expect(first, isNull);
      expect(container.read(practiceRunProvider), isNull);
    });

    test('has no limit: every question once per round, then a new round', () async {
      final ids = [await run().start(english)];
      for (var i = 0; i < 6; i++) {
        ids.add(await run().next());
      }

      expect(ids.take(3).toSet(), {'en_1', 'en_2', 'en_3'});
      expect(ids.skip(3).take(3).toSet(), {'en_1', 'en_2', 'en_3'});
      for (var i = 1; i < ids.length; i++) {
        expect(ids[i], isNot(ids[i - 1]), reason: 'the same question twice in a row');
      }
      expect(container.read(practiceRunProvider)!.answeredCount, 6);
    });

    test('stop ends the practice', () async {
      await run().start(english);
      run().stop();
      expect(container.read(practiceRunProvider), isNull);
      expect(await run().next(), isNull);
    });
  });
}
