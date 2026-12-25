import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../data/data_providers.dart';
import '../../practice/logic/question_bank_provider.dart';
import '../logic/sessions_provider.dart';
import 'widgets/answer_player.dart';
import 'widgets/delivery_card.dart';

class FeedbackScreen extends ConsumerWidget {
  const FeedbackScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncSession = ref.watch(sessionByIdProvider(sessionId));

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

