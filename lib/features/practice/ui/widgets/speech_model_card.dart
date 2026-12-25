import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/speech/speech_providers.dart';

/// Download, progress and delete for the on-device speech model. Shows
/// nothing on platforms that need no model.
class SpeechModelCard extends ConsumerWidget {
  const SpeechModelCard({super.key, this.allowDelete = false});

  /// Profile offers deleting the model; the practice screen doesn't.
  final bool allowDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(speechModelProvider);
    final model = ref.watch(speechEngineProvider).model;
    if (!state.needed || model == null) return const SizedBox.shrink();
    final controller = ref.read(speechModelProvider.notifier);
    final sizeMb = (model.sizeBytes / (1024 * 1024)).round();
    final theme = Theme.of(context);

    final Widget body;
    if (state.downloaded == null) {
      body = const LinearProgressIndicator();
    } else if (state.isDownloading) {
      final p = state.progress!;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LinearProgressIndicator(value: p),
          const SizedBox(height: 6),
          Text('Downloading… ${(p * 100).floor()}% of $sizeMb MB. Keep the app open.'),
        ],
      );
    } else if (state.downloaded!) {
      body = Row(
        children: [
          const Icon(Icons.check_circle_outline),
          const SizedBox(width: 8),
          Expanded(child: Text('Ready. Transcription runs on this phone; audio never leaves it.')),
          if (allowDelete)
            TextButton(
              onPressed: () => _confirmDelete(context, controller, sizeMb),
              child: const Text('Delete'),
            ),
        ],
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Needed once to turn your recordings into text on this phone. '
            'Use Wi-Fi: the download is $sizeMb MB.',
          ),
          if (state.error != null) ...[
            const SizedBox(height: 6),
            Text(state.error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: controller.download,
            icon: const Icon(Icons.download),
            label: Text('Download ($sizeMb MB)'),
          ),
        ],
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Speech model: ${model.displayName}', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            body,
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, SpeechModelController controller, int sizeMb) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete the speech model?'),
        content: Text('This frees $sizeMb MB. You will need to download it again to record answers.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed == true) await controller.delete();
  }
}
