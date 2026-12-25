import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/user_progress.dart';

void main() {
  test('new users practise both languages', () {
    expect(UserProgress.initial().practiceLanguages, {PracticeLanguage.en, PracticeLanguage.fr});
  });

  test('round-trips practice languages through JSON', () {
    final progress = UserProgress.initial().copyWith(practiceLanguages: {PracticeLanguage.fr});
    final restored = UserProgress.fromJson(progress.toJson());

    expect(restored.practiceLanguages, {PracticeLanguage.fr});
  });

  test('older saved data with a target role falls back to both languages', () {
    final restored = UserProgress.fromJson({'streak': 3, 'xp': 40, 'targetRole': 'Mobile'});

    expect(restored.streak, 3);
    expect(restored.practiceLanguages, {PracticeLanguage.en, PracticeLanguage.fr});
  });

  test('unknown language codes are ignored', () {
    final restored = UserProgress.fromJson({'practiceLanguages': ['de', 'fr']});
    expect(restored.practiceLanguages, {PracticeLanguage.fr});
  });
}
