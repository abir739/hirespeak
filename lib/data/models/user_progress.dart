import 'practice_language.dart';

class UserProgress {
  const UserProgress({
    required this.streak,
    required this.xp,
    required this.completedQuestionIds,
    required this.weakAreas,
    required this.practiceLanguages,
    this.lastActiveDateIso,
    this.reminderTimeMinutes,
  });

  final int streak;
  final int xp;
  /// Languages the daily question is picked from.
  final Set<PracticeLanguage> practiceLanguages;
  final String? lastActiveDateIso; // yyyy-MM-dd
  final int? reminderTimeMinutes; // minutes from midnight (HH*60 + mm)
  final List<String> completedQuestionIds;
  final Map<String, int> weakAreas; // e.g. "tech" -> count

  int get level => (xp ~/ 200) + 1;

  UserProgress copyWith({
    int? streak,
    int? xp,
    Set<PracticeLanguage>? practiceLanguages,
    String? lastActiveDateIso,
    List<String>? completedQuestionIds,
    Map<String, int>? weakAreas,
    int? reminderTimeMinutes,
  }) {
    return UserProgress(
      streak: streak ?? this.streak,
      xp: xp ?? this.xp,
      practiceLanguages: practiceLanguages ?? this.practiceLanguages,
      lastActiveDateIso: lastActiveDateIso ?? this.lastActiveDateIso,
      completedQuestionIds: completedQuestionIds ?? this.completedQuestionIds,
      weakAreas: weakAreas ?? this.weakAreas,
      reminderTimeMinutes: reminderTimeMinutes ?? this.reminderTimeMinutes,
    );
  }

  Map<String, Object?> toJson() => {
        'streak': streak,
        'xp': xp,
        'practiceLanguages': practiceLanguages.map((l) => l.code).toList(),
        'lastActiveDateIso': lastActiveDateIso,
        'completedQuestionIds': completedQuestionIds,
        'weakAreas': weakAreas,
        'reminderTimeMinutes': reminderTimeMinutes,
      };

  static UserProgress fromJson(Map<String, Object?> json) => UserProgress(
        streak: (json['streak'] as num?)?.round() ?? 0,
        xp: (json['xp'] as num?)?.round() ?? 0,
        practiceLanguages: _languagesFromJson(json['practiceLanguages']),
        lastActiveDateIso: json['lastActiveDateIso'] as String?,
        completedQuestionIds: (json['completedQuestionIds'] as List?)?.cast<String>() ?? const [],
        weakAreas: ((json['weakAreas'] as Map?)?.cast<String, Object?>() ?? const <String, Object?>{})
            .map((k, v) => MapEntry(k, (v as num).round())),
        reminderTimeMinutes: (json['reminderTimeMinutes'] as num?)?.round(),
      );

  static UserProgress initial() => const UserProgress(
        streak: 0,
        xp: 0,
        practiceLanguages: {PracticeLanguage.en, PracticeLanguage.fr},
        lastActiveDateIso: null,
        completedQuestionIds: [],
        weakAreas: {},
        reminderTimeMinutes: null,
      );

  /// Reads stored language codes; older data without this field, or with
  /// unknown codes only, falls back to both languages.
  static Set<PracticeLanguage> _languagesFromJson(Object? raw) {
    final codes = raw is List ? raw.whereType<String>() : const <String>[];
    final languages = <PracticeLanguage>{};
    for (final code in codes) {
      for (final language in PracticeLanguage.values) {
        if (language.code == code) languages.add(language);
      }
    }
    return languages.isEmpty ? {PracticeLanguage.en, PracticeLanguage.fr} : languages;
  }
}
