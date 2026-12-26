import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../data/data_providers.dart';
import '../../coach/ui/coach_card.dart';
import '../../practice/logic/question_bank_provider.dart';
import '../logic/practice_run.dart';
import '../logic/sessions_provider.dart';
import 'widgets/answer_player.dart';
import 'widgets/delivery_card.dart';

class FeedbackScreen extends ConsumerWidget {
  const FeedbackScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncSession = ref.watch(sessionByIdProvider(sessionId));
    final run = ref.watch(practiceRunProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Feedback')),
      body: asyncSession.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
        data: (session) {
          if (session == null) {
            return const Center(child: Text('Session not found.'));
          }

          final q = ref.read(questionBankProvider).byId(session.questionId);
          if (q == null) {
            return Center(
              child: ref.watch(userQuestionsProvider).isLoading
                  ? const CircularProgressIndicator()
                  : const Text('This question is no longer in the library.'),
            );
          }
          final score = session.score;

          return Padding(
            padding: const EdgeInsets.all(16),
            child: ListView(
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Content score', style: Theme.of(context).textTheme.titleMedium),
                        Text(
                          'Key points covered and how complete the answer is.',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: LinearProgressIndicator(
                                value: score / 100.0,
                                minHeight: 10,
                                borderRadius: BorderRadius.circular(999),
                                backgroundColor: Colors.grey.shade200,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  score >= 75
                                      ? AppColors.success
                                      : score >= 60
                                          ? AppColors.primary
                                          : AppColors.streakAmber,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text('$score/100', style: Theme.of(context).textTheme.titleMedium),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(q.text, style: Theme.of(context).textTheme.bodyMedium),
                      ],
                    ),
                  ),
                ),
                if (session.metrics != null) ...[
                  const SizedBox(height: 16),
                  DeliveryCard(metrics: session.metrics!),
                ],
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Transcript', style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 8),
                        Text(session.transcript.isEmpty ? '(empty)' : session.transcript),
                        if (ref.watch(recordingPathProvider(session.sessionId)).value case final path?) ...[
                          const SizedBox(height: 8),
                          AnswerPlayer(path: path),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Keyword coverage', style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 10),
                        Text('Covered (${session.coveredKeywords.length})'),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final kw in session.coveredKeywords)
                              Chip(
                                label: Text(kw),
                                backgroundColor: AppColors.success.withValues(alpha: 0.10),
                                side: BorderSide(color: AppColors.success.withValues(alpha: 0.30)),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text('Missing (${session.missingKeywords.length})'),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final kw in session.missingKeywords)
                              Chip(
                                label: Text(kw),
                                backgroundColor: AppColors.streakAmber.withValues(alpha: 0.10),
                                side: BorderSide(color: AppColors.streakAmber.withValues(alpha: 0.30)),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                CoachCard(session: session, question: q),
                const SizedBox(height: 16),
                if (run != null && run.currentQuestionId == q.id)
                  _RunButtons(questionId: q.id, answered: run.answeredCount + 1)
                else
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () => context.go('/practice/session/${q.id}'),
                          icon: const Icon(Icons.replay),
                          label: const Text('Retry'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => context.go('/home'),
                          icon: const Icon(Icons.home),
                          label: const Text('Back to Home'),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}


/// Buttons shown while a free practice is in progress.
class _RunButtons extends ConsumerStatefulWidget {
  const _RunButtons({required this.questionId, required this.answered});

  final String questionId;

  /// Questions answered in this practice, including this one.
  final int answered;

  @override
  ConsumerState<_RunButtons> createState() => _RunButtonsState();
}

class _RunButtonsState extends ConsumerState<_RunButtons> {
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    final answered = widget.answered == 1 ? '1 question' : '${widget.answered} questions';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('$answered answered in this practice.', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _loading ? null : _next,
          icon: const Icon(Icons.skip_next),
          label: const Text('Next question'),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () => context.go('/practice/session/${widget.questionId}'),
                icon: const Icon(Icons.replay),
                label: const Text('Retry'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  ref.read(practiceRunProvider.notifier).stop();
                  context.go('/home');
                },
                icon: const Icon(Icons.flag_outlined),
                label: const Text('Finish'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _next() async {
    setState(() => _loading = true);
    final id = await ref.read(practiceRunProvider.notifier).next();
    if (!mounted) return;
    setState(() => _loading = false);
    context.go(id == null ? '/practice' : '/practice/session/$id');
  }
}
