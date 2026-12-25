import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/speech/speech_metrics.dart';
import 'answer_player.dart';

/// How the answer was delivered: length, pace, fillers and pauses.
class DeliveryCard extends StatelessWidget {
  const DeliveryCard({super.key, required this.metrics});

  final SpeechMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (low, high) = Pace.goodRange(metrics.language);
    final fillers = metrics.fillers.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Delivery', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            _MetricRow(
              icon: Icons.timer_outlined,
              value: formatClock(metrics.duration),
              advice: metrics.length.advice,
              good: metrics.length == AnswerLength.good,
            ),
            _MetricRow(
              icon: Icons.speed,
              value: '${metrics.wordsPerMinute.round()} words/min',
              advice: '${metrics.pace.advice} (target $low–$high)',
              good: metrics.pace == Pace.good,
            ),
            _MetricRow(
              icon: Icons.record_voice_over_outlined,
              value: metrics.fillerCount == 1 ? '1 filler' : '${metrics.fillerCount} fillers',
              advice: [
                metrics.fillerLevel.advice,
                if (fillers.isNotEmpty) fillers.take(4).map((e) => '"${e.key}" ×${e.value}').join(', '),
              ].join('\n'),
              good: metrics.fillerLevel == FillerLevel.low,
            ),
            _MetricRow(
              icon: Icons.pause_circle_outline,
              value: metrics.longPauses == 1 ? '1 long pause' : '${metrics.longPauses} long pauses',
              advice: metrics.longPauses == 0
                  ? 'No silences over 2 seconds'
                  : 'Silences over 2 seconds. A short pause to think is fine; long ones can sound unsure.',
              good: metrics.longPauses <= 1,
            ),
            const SizedBox(height: 4),
            Text(
              'Words come from the transcript, so a misheard word can change the numbers a little.',
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.icon, required this.value, required this.advice, required this.good});

  final IconData icon;
  final String value;
  final String advice;
  final bool good;

  @override
  Widget build(BuildContext context) {
    final color = good ? AppColors.success : AppColors.streakAmber;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: Theme.of(context).textTheme.titleSmall),
                Text(advice),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
