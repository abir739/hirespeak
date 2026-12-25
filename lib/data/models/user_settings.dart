import 'practice_language.dart';

/// Preferences that follow the user across devices.
class UserSettings {
  const UserSettings({
    required this.practiceLanguages,
    required this.onboardingCompleted,
    this.reminderTimeMinutes,
  });

  static const initial = UserSettings(
    practiceLanguages: {PracticeLanguage.en, PracticeLanguage.fr},
    onboardingCompleted: false,
  );

  /// Languages the daily question is picked from. Never empty.
  final Set<PracticeLanguage> practiceLanguages;

  final bool onboardingCompleted;

  /// Minutes after midnight (HH * 60 + mm), or null when no reminder is set.
  final int? reminderTimeMinutes;

  UserSettings copyWith({
    Set<PracticeLanguage>? practiceLanguages,
    bool? onboardingCompleted,
    int? Function()? reminderTimeMinutes,
  }) {
    return UserSettings(
      practiceLanguages: practiceLanguages ?? this.practiceLanguages,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      reminderTimeMinutes: reminderTimeMinutes != null ? reminderTimeMinutes() : this.reminderTimeMinutes,
    );
  }

  Map<String, Object?> toJson() => {
        'practiceLanguages': practiceLanguages.map((l) => l.code).toList(),
        'onboardingCompleted': onboardingCompleted,
        'reminderTimeMinutes': reminderTimeMinutes,
      };

  /// Tolerates missing or unknown values so older or partial data still
  /// loads.
  static UserSettings fromJson(Map<String, Object?> json) {
    final codes = json['practiceLanguages'];
    final languages = <PracticeLanguage>{
      if (codes is List)
        for (final language in PracticeLanguage.values)
          if (codes.contains(language.code)) language,
    };

    return UserSettings(
      practiceLanguages: languages.isEmpty ? initial.practiceLanguages : languages,
      onboardingCompleted: json['onboardingCompleted'] == true,
      reminderTimeMinutes: (json['reminderTimeMinutes'] as num?)?.round(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is UserSettings &&
      other.onboardingCompleted == onboardingCompleted &&
      other.reminderTimeMinutes == reminderTimeMinutes &&
      other.practiceLanguages.length == practiceLanguages.length &&
      other.practiceLanguages.containsAll(practiceLanguages);

  @override
  int get hashCode => Object.hash(
        onboardingCompleted,
        reminderTimeMinutes,
        Object.hashAllUnordered(practiceLanguages),
      );
}

/// Settings plus the time they were last changed, for last-write-wins sync.
class TimestampedSettings {
  const TimestampedSettings(this.settings, this.updatedAtMs);

  final UserSettings settings;
  final int updatedAtMs;
}
