/// A long enough job description for the "too short" check.
final sampleDescription = 'Senior Flutter Developer at Lumen Health. ${'You will build features in our Flutter app. ' * 10}';

Map<String, Object?> sampleQuestion(String category, String text) => {
      'category': category,
      'text': text,
      'intent': 'What they test.',
      'modelAnswer': 'In [project name], I built offline sync.',
      'keywords': ['offline', 'sync', 'tests'],
    };

/// A valid model answer, with [count] questions.
Map<String, Object?> sampleSetJson({int count = 8, String company = 'Lumen Health'}) => {
      'role': 'Senior Flutter Developer',
      'company': company,
      'skills': ['Flutter', 'Riverpod', 'Testing'],
      'questions': [
        for (var i = 0; i < count; i++)
          sampleQuestion(['hr', 'behavioural', 'technical', 'cv'][i % 4], 'Question number ${i + 1}?'),
      ],
    };
