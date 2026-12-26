import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/models/job.dart';
import '../../../data/models/question.dart';
import '../../practice/logic/practice_run.dart';
import '../../practice/logic/question_bank_provider.dart';
import '../../practice/ui/practice_screen.dart';
import '../logic/jobs_providers.dart';

/// One job offer and the questions made for it.
class JobScreen extends ConsumerWidget {
  const JobScreen({super.key, required this.jobId});

  final String jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = ref.watch(jobsProvider);
    final job = jobs.value?.where((j) => j.id == jobId).firstOrNull;
    if (job == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: jobs.isLoading ? const CircularProgressIndicator() : const Text('This job offer was deleted.')),
      );
    }

    final questions = ref.watch(questionBankProvider).questions.where((q) => q.tags.contains(job.tag)).toList();
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(job.role),
        actions: [
          IconButton(
            tooltip: 'Delete this job offer',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(context, ref, job),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text([if (job.company != null) job.company!, job.language.label].join(' · '), style: textTheme.titleMedium),
          if (job.skills.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final s in job.skills) Chip(label: Text(s), visualDensity: VisualDensity.compact)],
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: questions.isEmpty ? null : () => _practise(context, ref, job),
            icon: const Icon(Icons.play_arrow),
            label: Text('Practise these ${questions.length} questions'),
          ),
          const SizedBox(height: 12),
          Text(
            'Example answers are a starting point. Replace the [brackets] with your own facts, '
            'and change anything that is not true for you.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          for (final q in questions) _QuestionTile(question: q),
        ],
      ),
    );
  }

  Future<void> _practise(BuildContext context, WidgetRef ref, Job job) async {
    final id = await ref
        .read(practiceRunProvider.notifier)
        .start(PracticeFilter(languages: {job.language}, jobId: job.id));
    if (id != null && context.mounted) PracticeScreen.openWithQuestion(context, id);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Job job) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this job offer?'),
        content: const Text('Its questions are removed on every device. Your past answers are kept.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(jobActionsProvider).delete(job.id);
    if (!context.mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/jobs');
    }
  }
}

class _QuestionTile extends StatelessWidget {
  const _QuestionTile({required this.question});

  final Question question;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: ExpansionTile(
        title: Text(question.text),
        subtitle: Text(question.category.label),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (question.intent.isNotEmpty) ...[
            Text('What they want to know', style: textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(question.intent),
            const SizedBox(height: 12),
          ],
          Text('Example answer', style: textTheme.titleSmall),
          const SizedBox(height: 4),
          SelectableText(question.modelAnswer),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => PracticeScreen.openWithQuestion(context, question.id),
            icon: const Icon(Icons.mic_none),
            label: const Text('Practise this question'),
          ),
        ],
      ),
    );
  }
}
