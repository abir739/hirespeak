import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/speech/speech_metrics.dart';
import '../../../core/speech/speech_providers.dart';
import '../../../data/models/question.dart';
import '../logic/practice_controller.dart';
import '../logic/question_bank_provider.dart';
import 'widgets/answer_player.dart';
import 'widgets/speech_model_card.dart';

class PracticeSessionScreen extends ConsumerStatefulWidget {
  const PracticeSessionScreen({super.key, required this.questionId});

  final String questionId;

  @override
  ConsumerState<PracticeSessionScreen> createState() => _PracticeSessionScreenState();
}

class _PracticeSessionScreenState extends ConsumerState<PracticeSessionScreen> {
  final _transcript = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _transcript.dispose();
    super.dispose();
  }

  Future<void> _finish(PracticeSessionController controller) async {
    setState(() => _saving = true);
    try {
      final id = await controller.finish();
      if (id != null && mounted) context.pushReplacement('/practice/feedback/$id');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = ref.watch(questionBankProvider).byId(widget.questionId);
    if (q == null) {
      final stillLoading = ref.watch(userQuestionsProvider).isLoading;
      return Scaffold(
        appBar: AppBar(title: const Text('Practice')),
        body: Center(
          child: stillLoading
              ? const CircularProgressIndicator()
              : const Text('This question is no longer in the library.'),
        ),
      );
    }

    final provider = practiceSessionProvider(widget.questionId);
    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);

    // The transcript field follows the controller when a new transcript
    // arrives, and the controller follows the field while the user edits.
    ref.listen(provider.select((s) => s.phase), (previous, phase) {
      if (phase == PracticePhase.review || phase == PracticePhase.ready) {
        _transcript.text = ref.read(provider).transcript;
      }
    });

    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Practice')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '${q.language.label} • ${q.category.label}',
            style: theme.textTheme.labelLarge?.copyWith(color: AppColors.textMuted),
          ),
          const SizedBox(height: 8),
          Text(q.text, style: theme.textTheme.titleLarge),
          if (q.intent.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'What they are testing: ${q.intent}',
              style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
            ),
          ],
          const SizedBox(height: 12),
          _ModelAnswerCard(question: q),
          const SizedBox(height: 20),
          if (state.notice != null) ...[
            _Banner(text: state.notice!, icon: Icons.info_outline),
            const SizedBox(height: 12),
          ],
          if (state.error != null) ...[
            _Banner(text: state.error!, icon: Icons.error_outline, isError: true),
            const SizedBox(height: 12),
          ],
          switch (state.phase) {
            PracticePhase.ready => _ReadyPanel(question: q, controller: controller),
            PracticePhase.recording => _RecordingPanel(state: state, controller: controller),
            PracticePhase.transcribing => _TranscribingPanel(progress: state.progress),
            PracticePhase.review => _ReviewPanel(
                state: state,
                transcript: _transcript,
                saving: _saving,
                onChanged: controller.setTranscript,
                onRetake: controller.retake,
                onFinish: () => _finish(controller),
              ),
          },
        ],
      ),
    );
  }
}

class _ReadyPanel extends ConsumerWidget {
  const _ReadyPanel({required this.question, required this.controller});

  final Question question;
  final PracticeSessionController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final modelReady = ref.watch(speechModelProvider.select((s) => s.isReady));
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!modelReady) ...[
          const SpeechModelCard(),
          const SizedBox(height: 12),
        ],
        FilledButton.icon(
          onPressed: modelReady ? controller.start : null,
          icon: const Icon(Icons.mic),
          label: const Text('Record your answer'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: controller.typeInstead, child: const Text('Type instead')),
        const SizedBox(height: 8),
        Text(
          [
            'Aim for 45 seconds to 2 minutes.',
            if (question.category == QuestionCategory.behavioural)
              'Use STAR: situation, task, action, result.',
          ].join(' '),
          style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _RecordingPanel extends ConsumerWidget {
  const _RecordingPanel({required this.state, required this.controller});

  final PracticeSessionState state;
  final PracticeSessionController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final length = AnswerLength.of(state.elapsed);
    final color = length == AnswerLength.good ? AppColors.success : AppColors.streakAmber;
    final hint = switch (length) {
      AnswerLength.tooShort => 'Keep going',
      AnswerLength.good => 'Good length',
      AnswerLength.tooLong => 'Time to wrap up',
    };
    final hasLiveText = ref.watch(speechEngineProvider).hasLiveText;
    final maxMs = PracticeSessionController.maxDuration.inMilliseconds;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.fiber_manual_record, color: theme.colorScheme.error),
            const SizedBox(width: 6),
            Text(formatClock(state.elapsed), style: theme.textTheme.displaySmall),
          ],
        ),
        Text(hint, textAlign: TextAlign.center, style: theme.textTheme.titleMedium?.copyWith(color: color)),
        const SizedBox(height: 12),
        _TargetBar(elapsedMs: state.elapsed.inMilliseconds, maxMs: maxMs, color: color),
        const SizedBox(height: 16),
        _LevelMeter(dbfs: state.level),
        if (hasLiveText) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                state.liveText.isEmpty ? 'Listening…' : state.liveText,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: state.liveText.isEmpty ? AppColors.textMuted : null,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: controller.stop,
          icon: const Icon(Icons.stop),
          label: const Text('Stop'),
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            minimumSize: const Size.fromHeight(52),
          ),
        ),
        TextButton(onPressed: controller.retake, child: const Text('Cancel')),
      ],
    );
  }
}

/// Elapsed time on a bar with the 45 s – 2 min target marked.
class _TargetBar extends StatelessWidget {
  const _TargetBar({required this.elapsedMs, required this.maxMs, required this.color});

  final int elapsedMs;
  final int maxMs;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final start = AnswerLength.minGood.inMilliseconds / maxMs;
    final end = AnswerLength.maxGood.inMilliseconds / maxMs;
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        return Stack(
          children: [
            Container(
              height: 12,
              decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(6)),
            ),
            Positioned(
              left: w * start,
              width: w * (end - start),
              child: Container(
                height: 12,
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
            Container(
              height: 12,
              width: w * (elapsedMs / maxMs).clamp(0.0, 1.0),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
            ),
          ],
        );
      },
    );
  }
}

class _LevelMeter extends StatelessWidget {
  const _LevelMeter({required this.dbfs});

  final double? dbfs;

  @override
  Widget build(BuildContext context) {
    // -60 dBFS or quieter shows empty, 0 dBFS full.
    final value = dbfs == null ? 0.0 : ((dbfs! + 60) / 60).clamp(0.0, 1.0);
    return Row(
      children: [
        const Icon(Icons.mic, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: LinearProgressIndicator(
            value: value,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ],
    );
  }
}

class _TranscribingPanel extends StatelessWidget {
  const _TranscribingPanel({required this.progress});

  final int? progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            LinearProgressIndicator(value: progress == null ? null : progress! / 100),
            const SizedBox(height: 12),
            Text(
              progress == null ? 'Finishing the transcript…' : 'Transcribing on your phone… $progress%',
              style: theme.textTheme.titleMedium,
            ),
            if (progress != null) ...[
              const SizedBox(height: 6),
              Text(
                'This can take about as long as your answer. Keep the app open.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReviewPanel extends StatelessWidget {
  const _ReviewPanel({
    required this.state,
    required this.transcript,
    required this.saving,
    required this.onChanged,
    required this.onRetake,
    required this.onFinish,
  });

  final PracticeSessionState state;
  final TextEditingController transcript;
  final bool saving;
  final ValueChanged<String> onChanged;
  final VoidCallback onRetake;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recorded = state.recorded;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (recorded?.audioPath != null) ...[
          Text('Your recording (${formatClock(recorded!.duration)})', style: theme.textTheme.titleMedium),
          AnswerPlayer(path: recorded.audioPath!),
          const SizedBox(height: 12),
        ],
        Text('Your answer', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        TextField(
          controller: transcript,
          minLines: 5,
          maxLines: 12,
          onChanged: onChanged,
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            hintText: 'Type your answer…',
            helperText: recorded == null ? null : 'Fix any misheard words: your feedback uses this text.',
            helperMaxLines: 2,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: saving ? null : onRetake,
                icon: const Icon(Icons.replay),
                label: Text(recorded == null ? 'Back' : 'Retake'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ValueListenableBuilder(
                valueListenable: transcript,
                builder: (context, value, _) => FilledButton.icon(
                  onPressed: saving || value.text.trim().isEmpty ? null : onFinish,
                  icon: const Icon(Icons.check),
                  label: const Text('Get feedback'),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.icon, this.isError = false});

  final String text;
  final IconData icon;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isError ? scheme.errorContainer : scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: isError ? scheme.onErrorContainer : scheme.onSecondaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: isError ? scheme.onErrorContainer : scheme.onSecondaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}

/// Model answer and keywords, collapsed by default so the user answers first.
class _ModelAnswerCard extends StatelessWidget {
  const _ModelAnswerCard({required this.question});

  final Question question;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        title: const Text('Model answer'),
        subtitle: const Text('Try answering first, then compare.'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(question.modelAnswer),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final kw in question.keywords.take(8))
                Chip(
                  label: Text(kw),
                  side: const BorderSide(color: Colors.grey),
                  backgroundColor: Colors.white,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
