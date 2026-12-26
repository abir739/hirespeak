import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/data_providers.dart';
import '../../../data/models/practice_language.dart';
import '../../../data/models/question.dart';
import '../../../data/models/user_settings.dart';
import '../../../data/questions/personal_questions.dart';
import '../logic/practice_run.dart';
import '../logic/question_bank_provider.dart';

/// Free practice: choose what to practise, then answer questions one after
/// another for as long as you like.
class PracticeScreen extends ConsumerStatefulWidget {
  const PracticeScreen({super.key});

  static void openWithQuestion(BuildContext context, String questionId) {
    context.push('/practice/session/$questionId');
  }

  @override
  ConsumerState<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends ConsumerState<PracticeScreen> {
  /// Null until the user changes it: the languages from the settings apply.
  Set<PracticeLanguage>? _languages;
  QuestionCategory? _category;
  bool _onlyMine = false;
  bool _starting = false;

  @override
  Widget build(BuildContext context) {
    final bank = ref.watch(questionBankProvider);
    final Set<PracticeLanguage> fromSettings = ref.watch(
      settingsProvider.select((s) => (s.value ?? UserSettings.initial).practiceLanguages),
    );
    final languages = _languages ?? fromSettings;
    final hasPersonal = bank.questions.any((q) => PersonalQuestions.isPersonal(q.id));
    final filter = PracticeFilter(languages: languages, category: _category, onlyMine: _onlyMine && hasPersonal);
    final count = filter.apply(bank).length;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Practice')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Practise as long as you like', style: textTheme.titleMedium),
          const SizedBox(height: 4),
          Text('Questions you have never answered come first, then your weakest ones.', style: textTheme.bodyMedium),
          const SizedBox(height: 20),
          Text('Language', style: textTheme.labelLarge),
          const SizedBox(height: 8),
          SegmentedButton<PracticeLanguage>(
            multiSelectionEnabled: true,
            segments: [for (final l in PracticeLanguage.values) ButtonSegment(value: l, label: Text(l.label))],
            selected: languages,
            onSelectionChanged: (v) => setState(() => _languages = v),
          ),
          const SizedBox(height: 20),
          Text('Category', style: textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: _category == null,
                onSelected: (_) => setState(() => _category = null),
              ),
              for (final c in QuestionCategory.values)
                ChoiceChip(
                  label: Text(c.label),
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                ),
            ],
          ),
          if (hasPersonal) ...[
            const SizedBox(height: 12),
            FilterChip(
              label: const Text('Only my questions'),
              selected: _onlyMine,
              onSelected: (v) => setState(() => _onlyMine = v),
            ),
          ],
          const SizedBox(height: 24),
          Text(
            count == 0 ? 'No questions match these choices.' : '$count questions match.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: count == 0 || _starting ? null : () => _start(filter),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Start'),
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: () => context.go('/library'), child: const Text('Or pick one question in the Library')),
        ],
      ),
    );
  }

  Future<void> _start(PracticeFilter filter) async {
    setState(() => _starting = true);
    try {
      final id = await ref.read(practiceRunProvider.notifier).start(filter);
      if (id != null && mounted) PracticeScreen.openWithQuestion(context, id);
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }
}
