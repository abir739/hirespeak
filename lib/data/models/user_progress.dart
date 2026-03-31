class UserProgress {
  const UserProgress({
    required this.streak,
    required this.xp,
    required this.completedQuestionIds,
    required this.weakAreas,
    required this.targetRole,
    this.lastActiveDateIso,
    this.reminderTimeMinutes,
  });

  final int streak;
  final int xp;
  final String targetRole;
  final String? lastActiveDateIso; // yyyy-MM-dd
  final int? reminderTimeMinutes; // minutes from midnight (HH*60 + mm)
  final List<String> completedQuestionIds;
  final Map<String, int> weakAreas; // e.g. "tech" -> count

  int get level => (xp ~/ 200) + 1;

  UserProgress copyWith({
    int? streak,
    int? xp,
    String? targetRole,
    String? lastActiveDateIso,
    List<String>? completedQuestionIds,
    Map<String, int>? weakAreas,
    int? reminderTimeMinutes,
  }) {
    return UserProgress(
      streak: streak ?? this.streak,
      xp: xp ?? this.xp,
      targetRole: targetRole ?? this.targetRole,
      lastActiveDateIso: lastActiveDateIso ?? this.lastActiveDateIso,
      completedQuestionIds: completedQuestionIds ?? this.completedQuestionIds,
      weakAreas: weakAreas ?? this.weakAreas,
      reminderTimeMinutes: reminderTimeMinutes ?? this.reminderTimeMinutes,
    );
  }

  Map<String, Object?> toJson() => {
        'streak': streak,
        'xp': xp,
        'targetRole': targetRole,
        'lastActiveDateIso': lastActiveDateIso,
        'completedQuestionIds': completedQuestionIds,
        'weakAreas': weakAreas,
        'reminderTimeMinutes': reminderTimeMinutes,
      };

  static UserProgress fromJson(Map<String, Object?> json) => UserProgress(
        streak: (json['streak'] as num?)?.round() ?? 0,
        xp: (json['xp'] as num?)?.round() ?? 0,
        targetRole: (json['targetRole'] as String?) ?? 'Backend',
        lastActiveDateIso: json['lastActiveDateIso'] as String?,
        completedQuestionIds: (json['completedQuestionIds'] as List?)?.cast<String>() ?? const [],
        weakAreas: ((json['weakAreas'] as Map?)?.cast<String, Object?>() ?? const <String, Object?>{})
            .map((k, v) => MapEntry(k, (v as num).round())),
        reminderTimeMinutes: (json['reminderTimeMinutes'] as num?)?.round(),
      );

  static UserProgress initial() => const UserProgress(
        streak: 0,
        xp: 0,
        targetRole: 'Backend',
        lastActiveDateIso: null,
        completedQuestionIds: [],
        weakAreas: {},
        reminderTimeMinutes: null,
      );
}

