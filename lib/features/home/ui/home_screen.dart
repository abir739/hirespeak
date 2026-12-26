import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_strings.dart';
import '../../practice/logic/daily_question_provider.dart';
import '../../practice/logic/today_daily_session_provider.dart';
import '../../practice/ui/practice_screen.dart';
import '../../progress/logic/progress_provider.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final daily = ref.watch(dailyQuestionProvider);
    final progress = ref.watch(progressProvider);
    final todayDailySession = ref.watch(todayDailySessionProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.appName),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            Text(AppStrings.tagline, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            _StatsRow(
              streak: progress.streak,
              xp: progress.xp,
              level: progress.level,
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Practise freely', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    const Text('Answer questions one after another, for as long as you like.'),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => context.go('/practice'),
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Start practising'),
                    ),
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
                    Text('Prepare for a job offer', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    const Text('Paste an offer and practise the questions its interviewer would likely ask.'),
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: () => context.push('/jobs'),
                      icon: const Icon(Icons.work_outline),
                      label: const Text('My job offers'),
                    ),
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
                    Text('Question of the day', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(daily.question.text, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 12),
                    todayDailySession.when(
                      loading: () => FilledButton.icon(
                        onPressed: null,
                        icon: const Icon(Icons.mic),
                        label: const Text('Loading...'),
                      ),
                      error: (e, _) => FilledButton.icon(
                        onPressed: () {
                          PracticeScreen.openWithQuestion(context, daily.question.id);
                        },
                        icon: const Icon(Icons.mic),
                        label: const Text('Practise this question'),
                      ),
                      data: (session) {
                        if (session != null) {
                          return FilledButton.tonalIcon(
                            onPressed: () => context.push('/practice/feedback/${session.sessionId}'),
                            icon: const Icon(Icons.check_circle_outline),
                            label: const Text('View feedback'),
                          );
                        }

                        return FilledButton.icon(
                          onPressed: () {
                            PracticeScreen.openWithQuestion(context, daily.question.id);
                          },
                          icon: const Icon(Icons.mic),
                          label: const Text('Practise this question'),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    todayDailySession.when(
                      loading: () => const SizedBox.shrink(),
                      error: (error, stackTrace) => const SizedBox.shrink(),
                      data: (session) => Text(
                        session != null ? 'Completed today. Great job!' : 'Tip: Aim for clarity, structure, and key vocabulary.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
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
                    Text('Today', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(
                      progress.lastPracticeAt == null
                          ? 'No practice yet.'
                          : 'Last practice: ${DateFormat.yMMMd().add_Hm().format(progress.lastPracticeAt!)}',
                    ),
                    const SizedBox(height: 8),
                    Text('Completed questions: ${progress.completedQuestionIds.length}'),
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

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.streak, required this.xp, required this.level});

  final int streak;
  final int xp;
  final int level;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _StatCard(label: 'Streak', value: '$streak')),
        const SizedBox(width: 12),
        Expanded(child: _StatCard(label: 'XP', value: '$xp')),
        const SizedBox(width: 12),
        Expanded(child: _StatCard(label: 'Level', value: '$level')),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            Text(value, style: Theme.of(context).textTheme.titleLarge),
          ],
        ),
      ),
    );
  }
}

