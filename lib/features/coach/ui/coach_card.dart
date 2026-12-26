import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../data/models/question.dart';
import '../../../data/models/session_result.dart';
import '../logic/coach_providers.dart';
import '../logic/coach_review.dart';

/// AI feedback on one answer: asked for on demand, then saved.
class CoachCard extends ConsumerWidget {
  const CoachCard({super.key, required this.session, required this.question});

  final SessionResult session;
  final Question question;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final review = ref.watch(coachReviewProvider(session.sessionId)).value;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome, size: 20),
                const SizedBox(width: 8),
                Text('AI coach', style: textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 8),
            if (review != null) _ReviewView(review: review) else _AskCoach(session: session, question: question),
          ],
        ),
      ),
    );
  }
}

class _AskCoach extends ConsumerWidget {
  const _AskCoach({required this.session, required this.question});

  final SessionResult session;
  final Question question;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(answerCoachProvider) == null) {
      return const Text('AI feedback is not available in this build yet.');
    }
    final request = ref.watch(coachRequestProvider(session.sessionId));
    // Watched so the flag is loaded when the button is pressed.
    ref.watch(aiConsentProvider);
    if (request.loading) {
      return const Row(
        children: [
          SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 12),
          Expanded(child: Text('Reviewing your answer...')),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Language corrections, structure, and a better version of your own answer.',
        ),
        if (request.error != null) ...[
          const SizedBox(height: 8),
          Text(request.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => _ask(context, ref),
          icon: const Icon(Icons.auto_awesome),
          label: Text(request.error == null ? 'Get AI feedback' : 'Try again'),
        ),
      ],
    );
  }

  Future<void> _ask(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(coachRequestProvider(session.sessionId).notifier);
    final consented = await ref.read(aiConsentProvider.future);
    if (!context.mounted) return;
    if (!consented) {
      final accepted = await showDialog<bool>(context: context, builder: (_) => const _ConsentDialog());
      if (accepted != true) return;
      await controller.acceptAiUse();
    }
    await controller.request(session: session, question: question);
  }
}

class _ConsentDialog extends StatelessWidget {
  const _ConsentDialog();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Send your answer to the AI?'),
      content: const Text(
        'The text of your answer is sent to Google Gemini through Firebase. Your audio never leaves the device.\n\n'
        'This uses the free tier, where Google may use what you send to improve its products, and people may '
        'review it. Leave out anything private, such as names or figures you cannot share.\n\n'
        'You are asked once on this device.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Send')),
      ],
    );
  }
}

class _ReviewView extends StatelessWidget {
  const _ReviewView({required this.review});

  final CoachReview review;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(review.summary),
        if (review.star case final star?) ...[
          const SizedBox(height: 16),
          Text('STAR structure', style: textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final MapEntry(:key, :value) in star.parts.entries) _StarChip(part: key, level: value)],
          ),
        ],
        if (review.strengths.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('What worked', style: textTheme.titleSmall),
          for (final s in review.strengths) _Bullet(icon: Icons.check, color: AppColors.success, text: s),
        ],
        if (review.improvements.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('To improve', style: textTheme.titleSmall),
          for (final s in review.improvements) _Bullet(icon: Icons.arrow_forward, color: AppColors.streakAmber, text: s),
        ],
        const SizedBox(height: 16),
        Text('Language', style: textTheme.titleSmall),
        const SizedBox(height: 4),
        if (review.corrections.isEmpty)
          const Text('No language mistakes found.')
        else
          for (final c in review.corrections) _CorrectionTile(correction: c),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: Text('A better version of your answer', style: textTheme.titleSmall)),
            IconButton(
              tooltip: 'Copy',
              icon: const Icon(Icons.copy, size: 20),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: review.improvedAnswer));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied.')));
                }
              },
            ),
          ],
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(8),
          ),
          child: SelectableText(review.improvedAnswer),
        ),
        const SizedBox(height: 12),
        Text(
          'Words in [brackets] are details to add from your own experience. AI can make mistakes.',
          style: textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
        ),
      ],
    );
  }
}

class _StarChip extends StatelessWidget {
  const _StarChip({required this.part, required this.level});

  final String part;
  final StarLevel level;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (level) {
      StarLevel.clear => (AppColors.success, Icons.check_circle_outline),
      StarLevel.weak => (AppColors.streakAmber, Icons.error_outline),
      StarLevel.missing => (Theme.of(context).colorScheme.error, Icons.cancel_outlined),
    };
    return Chip(
      avatar: Icon(icon, size: 18, color: color),
      label: Text('$part: ${level.name}'),
      backgroundColor: color.withValues(alpha: 0.08),
      side: BorderSide(color: color.withValues(alpha: 0.30)),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _CorrectionTile extends StatelessWidget {
  const _CorrectionTile({required this.correction});

  final LanguageCorrection correction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            correction.original,
            style: textTheme.bodyMedium?.copyWith(
              decoration: TextDecoration.lineThrough,
              color: AppColors.textMuted,
            ),
          ),
          Text(correction.corrected, style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          Text(
            '${correction.kind.label}: ${correction.explanation}',
            style: textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}
