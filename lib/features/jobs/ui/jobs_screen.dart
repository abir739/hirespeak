import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/models/job.dart';
import '../logic/jobs_providers.dart';

/// The job offers the user prepares for.
class JobsScreen extends ConsumerWidget {
  const JobsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = ref.watch(jobsProvider);
    final canMake = ref.watch(jobMakerProvider) != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Job offers')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Paste a job offer to get the questions its interviewer would likely ask, '
            'with example answers, in English or French.',
          ),
          const SizedBox(height: 12),
          if (!canMake) ...[
            Text(
              'Making questions needs the AI, which is not set up in this version of the app.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: canMake ? () => context.push('/jobs/new') : null,
              icon: const Icon(Icons.add),
              label: const Text('Add a job offer'),
            ),
          ),
          const SizedBox(height: 16),
          ...switch (jobs) {
            AsyncData(value: final list) when list.isEmpty => const [Text('No job offers yet.')],
            AsyncData(value: final list) => [for (final job in list) _JobTile(job: job)],
            AsyncError(:final error) => [Text('Could not load job offers: $error')],
            _ => const [Center(child: CircularProgressIndicator())],
          },
        ],
      ),
    );
  }
}

class _JobTile extends StatelessWidget {
  const _JobTile({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context) {
    final date = MaterialLocalizations.of(context).formatMediumDate(DateTime.fromMillisecondsSinceEpoch(job.createdAtMs));
    return Card(
      child: ListTile(
        title: Text(job.role),
        subtitle: Text([if (job.company != null) job.company!, job.language.label, date].join(' · ')),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/jobs/${job.id}'),
      ),
    );
  }
}
