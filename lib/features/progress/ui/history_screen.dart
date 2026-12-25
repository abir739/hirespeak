import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../data/data_providers.dart';
import '../../../data/models/session_result.dart';
import '../../practice/logic/question_bank_provider.dart';
import '../../practice/ui/widgets/answer_player.dart';

/// Every past answer, newest first; tapping one opens its feedback.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(sessionsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Practice history')),
      body: sessions.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
        data: (list) => list.isEmpty
            ? const Center(child: Text('No answers yet. Practise a question to start your history.'))
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                separatorBuilder: (context, index) => const SizedBox(height: 8),
                itemBuilder: (context, i) => _SessionTile(session: list[i]),
              ),
      ),
    );
  }
}

class _SessionTile extends ConsumerWidget {
  const _SessionTile({required this.session});

  final SessionResult session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final question = ref.watch(questionBankProvider).byId(session.questionId);
    final hasRecording = ref.watch(recordedSessionIdsProvider).value?.contains(session.sessionId) ?? false;
    final when = DateFormat.yMMMd().add_Hm().format(DateTime.fromMillisecondsSinceEpoch(session.timestampMs));
    final metrics = session.metrics;

    final details = [
      when,
      if (metrics != null) ...[
        formatClock(metrics.duration),
        '${metrics.wordsPerMinute.round()} wpm',
        metrics.fillerCount == 1 ? '1 filler' : '${metrics.fillerCount} fillers',
      ],
    ].join(' · ');

    return Card(
      child: ListTile(
        onTap: () => context.push('/practice/feedback/${session.sessionId}'),
        title: Text(
          question?.text ?? 'Question no longer in the library',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(details, style: const TextStyle(color: AppColors.textMuted)),
        leading: CircleAvatar(child: Text('${session.score}')),
        trailing: hasRecording ? const Icon(Icons.graphic_eq, semanticLabel: 'Has a recording') : null,
      ),
    );
  }
}
