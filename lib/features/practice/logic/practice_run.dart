import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/data_providers.dart';
import '../../../data/models/job.dart';
import '../../../data/models/practice_language.dart';
import '../../../data/models/question.dart';
import '../../../data/models/session_result.dart';
import '../../../data/questions/personal_questions.dart';
import '../../../data/questions/question_bank.dart';
import 'question_bank_provider.dart';

/// Which questions a free practice draws from.
class PracticeFilter {
  const PracticeFilter({required this.languages, this.category, this.onlyMine = false, this.jobId});

  /// Never empty: the language picker requires one selection.
  final Set<PracticeLanguage> languages;

  /// Null means every category.
  final QuestionCategory? category;

  /// Only the questions the user imported.
  final bool onlyMine;

  /// Only the questions made for this job offer.
  final String? jobId;

  List<Question> apply(QuestionBank bank) {
    return bank
        .filter(languages: languages, category: category)
        .where((q) => !onlyMine || PersonalQuestions.isPersonal(q.id))
        .where((q) => jobId == null || q.tags.contains(Job.tagFor(jobId!)))
        .toList();
  }
}

/// Chooses the next question of a free practice.
///
/// Questions already answered in this practice are skipped until every
/// matching question has been answered once. Among the rest, questions never
/// practised come first, in random order; then the weakest ones, by their
/// latest score, the least recently practised first on a tie.
class NextQuestionPicker {
  NextQuestionPicker({Random? random}) : _random = random ?? Random();

  final Random _random;

  /// Returns null only when [candidates] is empty.
  Question? pick({
    required List<Question> candidates,
    required Iterable<SessionResult> history,
    Set<String> answeredInRun = const {},
  }) {
    if (candidates.isEmpty) return null;

    var pool = candidates.where((q) => !answeredInRun.contains(q.id)).toList();
    if (pool.isEmpty) pool = List.of(candidates);

    final latest = <String, SessionResult>{};
    for (final s in history) {
      final seen = latest[s.questionId];
      if (seen == null || s.timestampMs > seen.timestampMs) latest[s.questionId] = s;
    }

    final fresh = pool.where((q) => !latest.containsKey(q.id)).toList();
    if (fresh.isNotEmpty) return fresh[_random.nextInt(fresh.length)];

    pool.sort((a, b) {
      final sa = latest[a.id]!, sb = latest[b.id]!;
      final byScore = sa.score.compareTo(sb.score);
      return byScore != 0 ? byScore : sa.timestampMs.compareTo(sb.timestampMs);
    });
    return pool.first;
  }
}

/// A free practice in progress: answer questions one after another, with no
/// limit, until the user stops.
class PracticeRun {
  const PracticeRun({
    required this.filter,
    required this.currentQuestionId,
    this.roundIds = const {},
    this.answeredCount = 0,
  });

  final PracticeFilter filter;

  /// The question being answered now.
  final String currentQuestionId;

  /// Questions already answered in the current round. A round ends when
  /// every matching question has been answered once.
  final Set<String> roundIds;

  /// Questions answered in this practice, not counting the current one.
  final int answeredCount;
}

final nextQuestionPickerProvider = Provider<NextQuestionPicker>((ref) => NextQuestionPicker());

/// The free practice in progress, or null. Kept in memory only: a practice
/// is a sitting, and every answer is already saved as a session.
final practiceRunProvider = NotifierProvider<PracticeRunController, PracticeRun?>(PracticeRunController.new);

class PracticeRunController extends Notifier<PracticeRun?> {
  @override
  PracticeRun? build() => null;

  /// Starts a practice and returns its first question id, or null when no
  /// question matches [filter].
  Future<String?> start(PracticeFilter filter) async {
    final first = await _pick(filter, const {});
    state = first == null ? null : PracticeRun(filter: filter, currentQuestionId: first.id);
    return first?.id;
  }

  /// Counts the current question as answered and moves to the next one.
  /// Returns its id, or null when there is no practice.
  Future<String?> next() async {
    final run = state;
    if (run == null) return null;
    var round = {...run.roundIds, run.currentQuestionId};
    final candidates = run.filter.apply(ref.read(questionBankProvider));
    // Once every question has been answered, a new round starts. The
    // question just answered still can't come straight back.
    final roundDone = candidates.every((q) => round.contains(q.id));
    final next = await _pick(run.filter, roundDone ? {run.currentQuestionId} : round);
    if (next == null) {
      state = null;
      return null;
    }
    if (roundDone) round = {};
    state = PracticeRun(
      filter: run.filter,
      currentQuestionId: next.id,
      roundIds: round,
      answeredCount: run.answeredCount + 1,
    );
    return next.id;
  }

  void stop() => state = null;

  Future<Question?> _pick(PracticeFilter filter, Set<String> answered) async {
    // Straight from the database: a stream provider that nothing listens to
    // is paused, so awaiting its first value could wait forever.
    final history = await ref.read(appDatabaseProvider).allSessions();
    return ref
        .read(nextQuestionPickerProvider)
        .pick(candidates: filter.apply(ref.read(questionBankProvider)), history: history, answeredInRun: answered);
  }
}
