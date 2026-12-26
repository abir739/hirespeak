import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/features/jobs/logic/job_language.dart';

void main() {
  test('a French offer is recognised', () {
    expect(
      guessJobLanguage('Vous rejoindrez notre équipe pour développer les nouvelles fonctionnalités de la plateforme.'),
      PracticeLanguage.fr,
    );
  });

  test('an English offer is recognised', () {
    expect(
      guessJobLanguage('You will join our team and build the new features of the platform with our designers.'),
      PracticeLanguage.en,
    );
  });

  test('a few words are not enough to tell', () {
    expect(guessJobLanguage('Flutter developer'), isNull);
    expect(guessJobLanguage(''), isNull);
  });
}
