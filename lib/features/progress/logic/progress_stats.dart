import '../../../data/models/session_result.dart';
import '../../../data/questions/question_bank.dart';

/// Progress figures, always computed from the session history.
///
/// Nothing here is stored: deriving it from sessions means two devices that
/// sync the same sessions always show the same streak and XP.
class ProgressStats {
  const ProgressStats({
    required this.streak,
    required this.xp,
    required this.completedQuestionIds,
    required this.weakAreas,
    this.lastPracticeAt,
  });

  static const empty = ProgressStats(streak: 0, xp: 0, completedQuestionIds: {}, weakAreas: {});

  /// Score under which a session counts toward a weak area.
  static const weakScoreThreshold = 60;

  /// Consecutive days with at least one session, ending today or yesterday.
  final int streak;

  final int xp;

  final Set<String> completedQuestionIds;

  /// Number of weak sessions per question category name.
  final Map<String, int> weakAreas;

  /// Time of the most recent session, or null before the first one.
  final DateTime? lastPracticeAt;

  int get level => (xp ~/ 200) + 1;

  /// XP earned by one session: 10 to 25 depending on its score.
  static int xpFor(SessionResult session) => (10 + session.score ~/ 10).clamp(10, 25);

  static ProgressStats fromSessions(
    Iterable<SessionResult> sessions, {
    required QuestionBank bank,
    required DateTime now,
  }) {
    var xp = 0;
    final completed = <String>{};
    final weakAreas = <String, int>{};
    final activeDays = <DateTime>{};
    var lastTimestampMs = -1;

    for (final session in sessions) {
      xp += xpFor(session);
      completed.add(session.questionId);
      if (session.timestampMs > lastTimestampMs) lastTimestampMs = session.timestampMs;
      activeDays.add(_day(DateTime.fromMillisecondsSinceEpoch(session.timestampMs)));

      final category = bank.byId(session.questionId)?.category.name;
      if (category != null && session.score < weakScoreThreshold) {
        weakAreas.update(category, (count) => count + 1, ifAbsent: () => 1);
      }
    }

    return ProgressStats(
      streak: _streak(activeDays, _day(now)),
      xp: xp,
      completedQuestionIds: completed,
      weakAreas: weakAreas,
      lastPracticeAt: lastTimestampMs < 0 ? null : DateTime.fromMillisecondsSinceEpoch(lastTimestampMs),
    );
  }

  static DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

  static int _streak(Set<DateTime> activeDays, DateTime today) {
    // Practising today is optional for keeping the streak alive until midnight.
    var day = activeDays.contains(today) ? today : _previous(today);
    var streak = 0;
    while (activeDays.contains(day)) {
      streak++;
      day = _previous(day);
    }
    return streak;
  }

  // Calendar arithmetic instead of subtracting 24 hours, so daylight saving
  // changes don't skip or repeat a day.
  static DateTime _previous(DateTime day) => DateTime(day.year, day.month, day.day - 1);
}
