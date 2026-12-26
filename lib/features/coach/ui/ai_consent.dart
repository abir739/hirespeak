import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/data_providers.dart';
import '../logic/coach_providers.dart';

/// Asks once per device before any text is sent to the AI. Returns whether
/// sending may go ahead.
///
/// The calling widget must watch [aiConsentProvider]: Riverpod 3 pauses a
/// stream provider nobody watches, and its future would never complete.
Future<bool> ensureAiConsent(BuildContext context, WidgetRef ref) async {
  if (await ref.read(aiConsentProvider.future)) return true;
  if (!context.mounted) return false;
  final accepted = await showDialog<bool>(context: context, builder: (_) => const _AiConsentDialog());
  if (accepted != true) return false;
  await ref.read(appDatabaseProvider).writeAiConsent(true, nowMs: DateTime.now().millisecondsSinceEpoch);
  return true;
}

class _AiConsentDialog extends StatelessWidget {
  const _AiConsentDialog();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Send text to the AI?'),
      content: const Text(
        'The text you choose to send (the transcript of an answer, a job description, what you write about '
        'yourself) goes to Google Gemini through Firebase. Your audio never leaves the device.\n\n'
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
