import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/data_providers.dart';
import '../logic/progress_provider.dart';

class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final sessionCount = ref.watch(sessionsProvider).value?.length ?? 0;
    final weak = progress.weakAreas.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      appBar: AppBar(title: const Text('Progress')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Overview', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text('Streak: ${progress.streak}'),
                    Text('XP: ${progress.xp} (Level ${progress.level})'),
                    Text('Completed: ${progress.completedQuestionIds.length} questions'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.history),
                title: const Text('Practice history'),
                subtitle: Text(sessionCount == 1 ? '1 answer' : '$sessionCount answers'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/progress/history'),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Weak areas', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    if (weak.isEmpty) const Text('No data yet. Complete a practice session.'),
                    for (final entry in weak.take(10))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text('${entry.key}: ${entry.value}'),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

