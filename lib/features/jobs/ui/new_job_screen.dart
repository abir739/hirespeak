import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/data_providers.dart';
import '../../../data/models/practice_language.dart';
import '../../coach/logic/coach_providers.dart';
import '../../coach/ui/ai_consent.dart';
import '../logic/job_language.dart';
import '../logic/job_prompt.dart';
import '../logic/jobs_providers.dart';

/// Paste a job offer and get questions made for it.
class NewJobScreen extends ConsumerStatefulWidget {
  const NewJobScreen({super.key});

  @override
  ConsumerState<NewJobScreen> createState() => _NewJobScreenState();
}

class _NewJobScreenState extends ConsumerState<NewJobScreen> {
  final _description = TextEditingController();
  final _background = TextEditingController();
  bool _backgroundLoaded = false;

  /// Chosen by the user; until then, guessed from the description.
  PracticeLanguage? _language;
  PracticeLanguage? _guessed;

  @override
  void initState() {
    super.initState();
    ref.read(appDatabaseProvider).readAiBackground().then((saved) {
      if (!mounted || _backgroundLoaded) return;
      _background.text = saved;
      setState(() => _backgroundLoaded = true);
    });
  }

  @override
  void dispose() {
    _description.dispose();
    _background.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(newJobProvider);
    ref.watch(aiConsentProvider); // keeps it ready for ensureAiConsent
    final fallback = ref.watch(settingsProvider).value?.practiceLanguages.first ?? PracticeLanguage.en;
    final language = _language ?? _guessed ?? fallback;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('New job offer')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _description,
            enabled: !state.loading,
            minLines: 8,
            maxLines: 16,
            maxLength: JobPrompt.maxDescriptionChars,
            decoration: const InputDecoration(
              labelText: 'Job description',
              hintText: 'Paste the whole offer: the role, the missions and the profile they look for.',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
            onChanged: (text) => setState(() => _guessed = guessJobLanguage(text)),
          ),
          const SizedBox(height: 8),
          Text('Interview language', style: textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<PracticeLanguage>(
            segments: [for (final l in PracticeLanguage.values) ButtonSegment(value: l, label: Text(l.label))],
            selected: {language},
            onSelectionChanged: state.loading ? null : (v) => setState(() => _language = v.first),
          ),
          const SizedBox(height: 16),
          Text('About you (optional)', style: textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
            'Your experience and skills, for example from your CV. Example answers then use your real '
            'experience instead of [placeholders]. Kept on this device and reused next time.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _background,
            enabled: !state.loading,
            minLines: 3,
            maxLines: 8,
            maxLength: JobPrompt.maxBackgroundChars,
            decoration: const InputDecoration(
              hintText: 'Mobile developer, 3 years. Built a booking app in Flutter with Firebase...',
              border: OutlineInputBorder(),
            ),
          ),
          if (state.error case final error?) ...[
            const SizedBox(height: 8),
            Text(error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 12),
          if (state.loading)
            const Row(
              children: [
                SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                SizedBox(width: 12),
                Expanded(child: Text('Making your questions... This takes about 15 seconds.')),
              ],
            )
          else
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: () => _make(language),
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Make my questions'),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _make(PracticeLanguage language) async {
    FocusScope.of(context).unfocus();
    if (!await ensureAiConsent(context, ref)) return;
    final id = await ref.read(newJobProvider.notifier).create(
          description: _description.text,
          language: language,
          background: _background.text,
        );
    if (id != null && mounted) context.pushReplacement('/jobs/$id');
  }
}
