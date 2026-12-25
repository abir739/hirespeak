import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/question.dart';
import 'package:hirespeak/data/questions/question_bank.dart';
import 'package:hirespeak/features/progress/logic/progress_stats.dart';

import '../../helpers/test_data.dart';

final bank = QuestionBank([
  const Question(
    id: 'hr_q',
    language: PracticeLanguage.en,
    category: QuestionCategory.hr,
    text: 'q',
    modelAnswer: 'a',
    keywords: [],
  ),
  const Question(
    id: 'tech_q',
    language: PracticeLanguage.fr,
    category: QuestionCategory.technical,
    text: 'q',
    modelAnswer: 'a',
    keywords: [],
  ),
]);

final today = DateTime(2027, 3, 15, 18);

ProgressStats statsFor(List<DateTime> days) => ProgressStats.fromSessions(
      [for (var i = 0; i < days.length; i++) session('s$i', questionId: 'hr_q', at: days[i])],
      bank: bank,
      now: today,
    );

void main() {
  test('no sessions gives empty stats', () {
    final stats = ProgressStats.fromSessions([], bank: bank, now: today);

    expect(stats.streak, 0);
    expect(stats.xp, 0);
    expect(stats.level, 1);
    expect(stats.lastPracticeAt, isNull);
  });

  group('streak', () {
    test('counts consecutive days ending today', () {
      expect(statsFor([DateTime(2027, 3, 13), DateTime(2027, 3, 14), DateTime(2027, 3, 15, 9)]).streak, 3);
    });

    test('is still alive if the last practice was yesterday', () {
      expect(statsFor([DateTime(2027, 3, 13), DateTime(2027, 3, 14)]).streak, 2);
    });

    test('resets after a missed day', () {
      expect(statsFor([DateTime(2027, 3, 12), DateTime(2027, 3, 13)]).streak, 0);
    });

    test('several sessions on one day count once', () {
      expect(statsFor([DateTime(2027, 3, 15, 8), DateTime(2027, 3, 15, 20)]).streak, 1);
    });

    test('a gap breaks the run even with older practice', () {
      expect(statsFor([DateTime(2027, 3, 10), DateTime(2027, 3, 11), DateTime(2027, 3, 15)]).streak, 1);
    });

    test('crosses a daylight saving change without skipping a day', () {
      // Clocks change on the last Sunday of March in Europe.
      final stats = ProgressStats.fromSessions(
        [
          session('a', at: DateTime(2027, 3, 27, 12)),
          session('b', at: DateTime(2027, 3, 28, 12)),
          session('c', at: DateTime(2027, 3, 29, 12)),
        ],
        bank: bank,
        now: DateTime(2027, 3, 29, 20),
      );
      expect(stats.streak, 3);
    });
  });

  test('XP is 10 to 25 per session depending on score', () {
    expect(ProgressStats.xpFor(session('a', score: 0)), 10);
    expect(ProgressStats.xpFor(session('a', score: 75)), 17);
    expect(ProgressStats.xpFor(session('a', score: 100)), 20);

    final stats = ProgressStats.fromSessions(
      [session('a', score: 0), session('b', score: 100)],
      bank: bank,
      now: today,
    );
    expect(stats.xp, 30);
  });

  test('weak areas count low-scoring sessions per category', () {
    final stats = ProgressStats.fromSessions(
      [
        session('a', questionId: 'hr_q', score: 30),
        session('b', questionId: 'hr_q', score: 59),
        session('c', questionId: 'tech_q', score: 60),
        session('d', questionId: 'tech_q', score: 10),
        session('e', questionId: 'deleted_question', score: 0),
      ],
      bank: bank,
      now: today,
    );

    expect(stats.weakAreas, {'hr': 2, 'technical': 1});
  });

  test('tracks completed questions and the last practice time', () {
    final stats = ProgressStats.fromSessions(
      [
        session('a', questionId: 'hr_q', at: DateTime(2027, 3, 1)),
        session('b', questionId: 'hr_q', at: DateTime(2027, 3, 5)),
        session('c', questionId: 'tech_q', at: DateTime(2027, 3, 3)),
      ],
      bank: bank,
      now: today,
    );

    expect(stats.completedQuestionIds, {'hr_q', 'tech_q'});
    expect(stats.lastPracticeAt, DateTime(2027, 3, 5));
  });
}
