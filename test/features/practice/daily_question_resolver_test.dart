import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/question.dart';
import 'package:hirespeak/features/practice/logic/daily_question_provider.dart';

Question _q(String id) => Question(
      id: id,
      language: PracticeLanguage.en,
      category: QuestionCategory.hr,
      text: id,
      modelAnswer: id,
      keywords: const [],
    );

void main() {
  final questions = [_q('a'), _q('b'), _q('c')];
  final resolver = DailyQuestionResolver(questions);

  test('is stable within a day', () {
    final morning = resolver.resolve(DateTime(2027, 1, 10, 7));
    final night = resolver.resolve(DateTime(2027, 1, 10, 23, 59));

    expect(morning.question.id, night.question.id);
    expect(morning.dateIso, '2027-01-10');
  });

  test('rotates through every question before repeating', () {
    final ids = [
      for (var day = 10; day < 13; day++) resolver.resolve(DateTime(2027, 1, day)).question.id,
    ];

    expect(ids.toSet(), {'a', 'b', 'c'});
    expect(resolver.resolve(DateTime(2027, 1, 13)).question.id, ids.first);
  });
}
