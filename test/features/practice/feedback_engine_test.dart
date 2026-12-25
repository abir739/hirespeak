import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/question.dart';
import 'package:hirespeak/features/practice/logic/feedback_engine.dart';

Question _question(List<String> keywords) => Question(
      id: 'q_test',
      text: 'Test question',
      language: PracticeLanguage.en,
      category: QuestionCategory.hr,
      modelAnswer: '',
      keywords: keywords,
    );

void main() {
  const engine = FeedbackEngine();

  test('an empty transcript scores zero and misses every keyword', () {
    final result = engine.evaluate(question: _question(['team', 'release']), transcript: '   ');

    expect(result.score, 0);
    expect(result.coveredKeywords, isEmpty);
    expect(result.missingKeywords, ['release', 'team']);
  });

  test('French keywords with accents match a transcript without them', () {
    final result = engine.evaluate(
      question: _question(['équipe', 'réalisé', 'développement']),
      transcript: "J'ai realise ce projet avec l'equipe de developpement.",
    );

    expect(result.coveredKeywords, ['développement', 'réalisé', 'équipe']);
    expect(result.missingKeywords, isEmpty);
  });

  test('transcripts with accents match keywords without them', () {
    final result = engine.evaluate(
      question: _question(['equipe']),
      transcript: 'Mon équipe est géniale.',
    );

    expect(result.coveredKeywords, ['equipe']);
  });

  test('a keyword does not match inside another word', () {
    final result = engine.evaluate(
      question: _question(['ship']),
      transcript: 'We built a strong relationship with the client.',
    );

    expect(result.missingKeywords, ['ship']);
  });

  test('full keyword coverage with a long enough answer scores 100', () {
    final longAnswer = List.filled(60, 'release').join(' ');
    final result = engine.evaluate(question: _question(['release']), transcript: longAnswer);

    expect(result.score, 100);
  });

  test('score combines 70% keyword coverage and 30% length', () {
    // 1 of 2 keywords covered, 11 words out of the 55-word target.
    final result = engine.evaluate(
      question: _question(['team', 'release']),
      transcript: 'my team worked hard every single day on the new app',
    );

    expect(result.score, (0.5 * 70 + (11 / 55) * 30).round());
  });
}
