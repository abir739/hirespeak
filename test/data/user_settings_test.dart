import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/user_settings.dart';

void main() {
  test('initial settings practise both languages and need onboarding', () {
    expect(UserSettings.initial.practiceLanguages, {PracticeLanguage.en, PracticeLanguage.fr});
    expect(UserSettings.initial.onboardingCompleted, isFalse);
    expect(UserSettings.initial.reminderTimeMinutes, isNull);
  });

  test('round-trip through JSON', () {
    const settings = UserSettings(
      practiceLanguages: {PracticeLanguage.fr},
      onboardingCompleted: true,
      reminderTimeMinutes: 18 * 60,
    );
    expect(UserSettings.fromJson(settings.toJson()), settings);
  });

  test('missing or unknown languages fall back to both', () {
    expect(UserSettings.fromJson({}).practiceLanguages, UserSettings.initial.practiceLanguages);
    expect(
      UserSettings.fromJson({'practiceLanguages': ['de']}).practiceLanguages,
      UserSettings.initial.practiceLanguages,
    );
    expect(UserSettings.fromJson({'practiceLanguages': ['de', 'fr']}).practiceLanguages, {PracticeLanguage.fr});
  });

  test('copyWith can clear the reminder', () {
    const withReminder = UserSettings(
      practiceLanguages: {PracticeLanguage.en},
      onboardingCompleted: true,
      reminderTimeMinutes: 600,
    );

    expect(withReminder.copyWith(reminderTimeMinutes: () => null).reminderTimeMinutes, isNull);
    expect(withReminder.copyWith(onboardingCompleted: false).reminderTimeMinutes, 600);
  });

  test('equality ignores language order', () {
    const a = UserSettings(practiceLanguages: {PracticeLanguage.en, PracticeLanguage.fr}, onboardingCompleted: true);
    const b = UserSettings(practiceLanguages: {PracticeLanguage.fr, PracticeLanguage.en}, onboardingCompleted: true);
    expect(a, b);
    expect(a.hashCode, b.hashCode);
  });
}
