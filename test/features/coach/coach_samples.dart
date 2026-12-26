import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/question.dart';

const sampleTranscript = 'I have work with Flutter since three years and I lead the release of our app.';

/// A valid model answer about [sampleTranscript].
Map<String, Object?> sampleReviewJson({bool withStar = true}) => {
      'summary': 'A clear answer with a concrete result.',
      if (withStar) 'star': {'situation': 'clear', 'task': 'weak', 'action': 'clear', 'result': 'missing'},
      'strengths': ['You named the technology.'],
      'improvements': ['Say what the result was.'],
      'corrections': [
        {
          'original': 'I have work with Flutter since three years',
          'corrected': 'I have worked with Flutter for three years',
          'explanation': 'Use the past participle, and "for" with a duration.',
          'kind': 'grammar',
        },
      ],
      'improvedAnswer': 'I have worked with Flutter for three years, and I led the release of our app to [number] users.',
    };

const behaviouralQuestion = Question(
  id: 'en_beh_test',
  language: PracticeLanguage.en,
  category: QuestionCategory.behavioural,
  text: 'Tell me about a time you led a release.',
  intent: 'Ownership and results.',
  modelAnswer: 'I led ...',
  keywords: ['release', 'result'],
);

const frenchHrQuestion = Question(
  id: 'fr_hr_test',
  language: PracticeLanguage.fr,
  category: QuestionCategory.hr,
  text: 'Présentez-vous.',
  modelAnswer: 'Je suis ...',
  keywords: [],
);
